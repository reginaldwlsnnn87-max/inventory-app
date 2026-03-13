import CoreGraphics
import Foundation
import os

/// Serial input pipeline for cursor/tap/scrub events.
///
/// Why this exists:
/// - Prevent event storms from raw gesture callbacks.
/// - Keep one source of truth for coalescing + throttling.
/// - Keep output ordering deterministic (pointer -> click, scrub cadence).
///
/// Tuning:
/// - `pointerDispatchInterval`: lower for more responsive cursor sends.
/// - `scrubDispatchInterval`: lower for faster seek stepping.
/// - `tapDebounceMs` and `tapAfterMoveSuppressionMs`: increase to reduce accidental taps.
final class TrackpadInputPipeline {
    struct Configuration: Equatable, Sendable {
        var pointerDispatchInterval: TimeInterval = 1.0 / 60.0
        var scrubDispatchInterval: TimeInterval = 1.0 / 14.0
        var tapDebounceMs: Double = 140
        var tapAfterMoveSuppressionMs: Double = 58
        var moveInputStormThresholdPerSecond: Double = 250
        var moveOutputStormThresholdPerSecond: Double = 95
        var scrubInputStormThresholdPerSecond: Double = 45
    }

    typealias PointerOutput = (CGSize, TimeInterval) -> Void
    typealias TapOutput = () -> Void
    typealias ScrubOutput = (TVCommand) -> Void
    typealias MetricsOutput = (TVPointerInputMetrics) -> Void

    private let queue = DispatchQueue(label: "com.reggieboi.pulseremote.trackpad.pipeline", qos: .userInteractive)
    private let logger = Logger(subsystem: "com.reggieboi.pulseremote", category: "InputPipeline")

    private var configuration: Configuration
    private var pointerOutput: PointerOutput?
    private var tapOutput: TapOutput?
    private var scrubOutput: ScrubOutput?
    private var metricsOutput: MetricsOutput?

    private var pointerTimer: DispatchSourceTimer?
    private var scrubDispatchWorkItem: DispatchWorkItem?
    private var pendingPointerDelta: CGSize = .zero
    private var pendingPointerTimestamp: TimeInterval = 0
    private var pendingScrubCommand: TVCommand?

    private var isPointerDeliveryInFlight = false
    private var isScrubDeliveryInFlight = false
    private var lastMoveInputAt: TimeInterval = 0
    private var lastTapDispatchAt: TimeInterval = 0
    private var lastScrubDispatchAt: TimeInterval = 0
    private var smartPlaybackEnabled = true

    private var metricsWindowStart = ProcessInfo.processInfo.systemUptime
    private var moveInputCount = 0
    private var moveOutputCount = 0
    private var scrubInputCount = 0
    private var scrubOutputCount = 0
    private var tapInputCount = 0
    private var tapOutputCount = 0
    private var droppedMoveCount = 0
    private var droppedTapCount = 0

    init(configuration: Configuration = .init()) {
        self.configuration = configuration
    }

    deinit {
        invalidate()
    }

    func setOutputs(
        pointer: PointerOutput?,
        tap: TapOutput?,
        scrub: ScrubOutput?,
        metrics: MetricsOutput?
    ) {
        queue.async { [weak self] in
            guard let self else { return }
            self.pointerOutput = pointer
            self.tapOutput = tap
            self.scrubOutput = scrub
            self.metricsOutput = metrics
        }
    }

    func setSmartPlaybackEnabled(_ enabled: Bool) {
        queue.async { [weak self] in
            self?.smartPlaybackEnabled = enabled
        }
    }

    func updateConfiguration(_ configuration: Configuration) {
        queue.async { [weak self] in
            self?.configuration = configuration
            self?.rebuildPointerTimerLocked()
        }
    }

    func invalidate() {
        queue.async { [weak self] in
            guard let self else { return }
            self.pointerTimer?.cancel()
            self.pointerTimer = nil
            self.scrubDispatchWorkItem?.cancel()
            self.scrubDispatchWorkItem = nil
            self.pendingPointerDelta = .zero
            self.pendingScrubCommand = nil
            self.isPointerDeliveryInFlight = false
            self.isScrubDeliveryInFlight = false
        }
    }

    func enqueuePointerMove(_ delta: CGSize, timestamp: TimeInterval) {
        guard delta.width.isFinite, delta.height.isFinite else { return }
        guard abs(delta.width) > 0.0001 || abs(delta.height) > 0.0001 else { return }

        queue.async { [weak self] in
            guard let self else { return }
            self.moveInputCount += 1
            self.lastMoveInputAt = timestamp
            if abs(self.pendingPointerDelta.width) > 0.0001 || abs(self.pendingPointerDelta.height) > 0.0001 {
                self.droppedMoveCount += 1 // coalesced intermediate movement
            }
            self.pendingPointerDelta.width += delta.width
            self.pendingPointerDelta.height += delta.height
            self.pendingPointerTimestamp = max(self.pendingPointerTimestamp, timestamp)
            self.ensurePointerTimerLocked()
            self.emitMetricsIfNeededLocked(now: timestamp)
        }
    }

    func enqueueTap(timestamp: TimeInterval) {
        queue.async { [weak self] in
            guard let self else { return }
            self.tapInputCount += 1

            let tapDebounce = self.configuration.tapDebounceMs / 1_000.0
            if timestamp - self.lastTapDispatchAt < tapDebounce {
                self.droppedTapCount += 1
                self.emitMetricsIfNeededLocked(now: timestamp)
                return
            }

            if timestamp - self.lastMoveInputAt < (self.configuration.tapAfterMoveSuppressionMs / 1_000.0) {
                self.droppedTapCount += 1
                self.emitMetricsIfNeededLocked(now: timestamp)
                return
            }

            self.flushPointerLocked(now: timestamp)
            self.lastTapDispatchAt = timestamp
            self.tapOutputCount += 1
            let tapOutput = self.tapOutput
            DispatchQueue.main.async {
                tapOutput?()
            }
            self.emitMetricsIfNeededLocked(now: timestamp)
        }
    }

    func enqueueScrubCommand(_ command: TVCommand, timestamp: TimeInterval) {
        queue.async { [weak self] in
            guard let self else { return }
            self.scrubInputCount += 1

            let interval = max(0.02, self.configuration.scrubDispatchInterval)
            let elapsed = timestamp - self.lastScrubDispatchAt
            if elapsed >= interval, !self.isScrubDeliveryInFlight {
                self.dispatchScrubLocked(command, timestamp: timestamp)
                self.emitMetricsIfNeededLocked(now: timestamp)
                return
            }

            self.pendingScrubCommand = command
            let delay = max(0.0, interval - elapsed)
            self.schedulePendingScrubDispatchLocked(after: delay)
            self.emitMetricsIfNeededLocked(now: timestamp)
        }
    }

    private func ensurePointerTimerLocked() {
        guard pointerTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        let interval = max(1.0 / 120.0, configuration.pointerDispatchInterval)
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            self.flushPointerLocked(now: now)
            self.emitMetricsIfNeededLocked(now: now)
        }
        pointerTimer = timer
        timer.resume()
    }

    private func rebuildPointerTimerLocked() {
        pointerTimer?.cancel()
        pointerTimer = nil
        if abs(pendingPointerDelta.width) > 0.0001 || abs(pendingPointerDelta.height) > 0.0001 {
            ensurePointerTimerLocked()
        }
    }

    private func flushPointerLocked(now: TimeInterval) {
        guard !isPointerDeliveryInFlight else { return }
        guard abs(pendingPointerDelta.width) > 0.0001 || abs(pendingPointerDelta.height) > 0.0001 else {
            stopPointerTimerIfIdleLocked()
            return
        }

        let delta = pendingPointerDelta
        let inputTimestamp = pendingPointerTimestamp
        pendingPointerDelta = .zero
        pendingPointerTimestamp = 0
        moveOutputCount += 1
        isPointerDeliveryInFlight = true

        let pointerOutput = self.pointerOutput
        DispatchQueue.main.async { [weak self] in
            pointerOutput?(delta, inputTimestamp)
            self?.queue.async { [weak self] in
                self?.isPointerDeliveryInFlight = false
                self?.stopPointerTimerIfIdleLocked()
            }
        }
    }

    private func stopPointerTimerIfIdleLocked() {
        guard !isPointerDeliveryInFlight else { return }
        guard abs(pendingPointerDelta.width) <= 0.0001, abs(pendingPointerDelta.height) <= 0.0001 else { return }
        pointerTimer?.cancel()
        pointerTimer = nil
    }

    private func schedulePendingScrubDispatchLocked(after delay: TimeInterval) {
        guard scrubDispatchWorkItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.scrubDispatchWorkItem = nil
            guard let pending = self.pendingScrubCommand else { return }
            self.pendingScrubCommand = nil
            let now = ProcessInfo.processInfo.systemUptime
            self.dispatchScrubLocked(pending, timestamp: now)
            self.emitMetricsIfNeededLocked(now: now)
        }
        scrubDispatchWorkItem = item
        queue.asyncAfter(deadline: .now() + max(0.0, delay), execute: item)
    }

    private func dispatchScrubLocked(_ command: TVCommand, timestamp: TimeInterval) {
        guard !isScrubDeliveryInFlight else {
            pendingScrubCommand = command
            return
        }

        isScrubDeliveryInFlight = true
        scrubOutputCount += 1
        lastScrubDispatchAt = timestamp
        let scrubOutput = self.scrubOutput
        DispatchQueue.main.async { [weak self] in
            scrubOutput?(command)
            self?.queue.async { [weak self] in
                self?.isScrubDeliveryInFlight = false
            }
        }
    }

    private func emitMetricsIfNeededLocked(now: TimeInterval) {
        let elapsed = now - metricsWindowStart
        guard elapsed >= 1.0 else { return }

        let moveInputRate = Double(moveInputCount) / elapsed
        let moveOutputRate = Double(moveOutputCount) / elapsed
        let scrubInputRate = Double(scrubInputCount) / elapsed
        let scrubOutputRate = Double(scrubOutputCount) / elapsed
        let tapInputRate = Double(tapInputCount) / elapsed
        let tapOutputRate = Double(tapOutputCount) / elapsed

        let storming =
            moveInputRate > configuration.moveInputStormThresholdPerSecond
            || moveOutputRate > configuration.moveOutputStormThresholdPerSecond
            || scrubInputRate > configuration.scrubInputStormThresholdPerSecond

        #if DEBUG
        if storming {
            let mode = smartPlaybackEnabled ? "smart" : "normal"
            logger.debug(
                "Input storm warning mode=\(mode, privacy: .public) move_in=\(moveInputRate, format: .fixed(precision: 1)) move_out=\(moveOutputRate, format: .fixed(precision: 1)) scrub_in=\(scrubInputRate, format: .fixed(precision: 1)) dropped_moves=\(self.droppedMoveCount) dropped_taps=\(self.droppedTapCount)"
            )
        }
        #endif

        let snapshot = TVPointerInputMetrics(
            moveInputPerSecond: moveInputRate,
            moveOutputPerSecond: moveOutputRate,
            scrubInputPerSecond: scrubInputRate,
            scrubOutputPerSecond: scrubOutputRate,
            tapInputPerSecond: tapInputRate,
            tapOutputPerSecond: tapOutputRate,
            droppedMoveEvents: droppedMoveCount,
            droppedTapEvents: droppedTapCount,
            isEventStorming: storming
        )

        let metricsOutput = self.metricsOutput
        DispatchQueue.main.async {
            metricsOutput?(snapshot)
        }

        metricsWindowStart = now
        moveInputCount = 0
        moveOutputCount = 0
        scrubInputCount = 0
        scrubOutputCount = 0
        tapInputCount = 0
        tapOutputCount = 0
        droppedMoveCount = 0
        droppedTapCount = 0
    }
}
