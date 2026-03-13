import CoreGraphics
import Foundation

enum CursorInputState: String, Equatable {
    case idle
    case moving
    case aiming
    case clickPending
    case dragging
    case scrubbing
}

struct CursorInputThresholds: Equatable {
    // Click intent gates.
    var dwellTimeMs: Double = 110
    var maxMovementForClick: CGFloat = 10
    var maxRecentMovementForClick: CGFloat = 2.2
    var recentMovementWindowMs: Double = 120
    var tapMovementAllowance: CGFloat = 2.6
    var clickDebounceMs: Double = 180

    // Motion intent gates.
    var minVelocityForMoving: CGFloat = 65
    var velocitySmoothingTauMs: Double = 70
    var dragTransitionDistance: CGFloat = 11

    // Scrub / drag mode.
    var scrubLongPressMs: Double = 280
    /// Scrub should only activate from a mostly-stationary hold. If movement crosses this
    /// threshold, the interaction is treated as cursor intent and scrub activation is rejected.
    var scrubActivationMovementAllowance: CGFloat = 8
    var scrubStepDistance: CGFloat = 14
    var scrubVelocityForMaxRate: CGFloat = 820
    var scrubAccelerationExponent: CGFloat = 1.08
    var scrubRepeatIntervalSlowMs: Double = 120
    var scrubRepeatIntervalFastMs: Double = 45
}

enum CursorInputOutput: Equatable {
    case pointerMove(CGSize)
    case click
    case scrubModeChanged(Bool)
    case scrubStep(TVCommand)
}

/// Gesture intent engine for cursor interactions.
///
/// Why this exists:
/// - Pointer UIs on webOS often misbehave if movement and click are sent without intent modeling.
/// - We separate "aiming" from "moving" and require stability before click to prevent accidental pause/select.
/// - Long-press enters scrub mode, which maps horizontal motion into D-pad seek steps for app-agnostic playback.
///
/// Tuning points:
/// - `dwellTimeMs` / `maxRecentMovementForClick`: raise to reduce accidental clicks.
/// - `scrubStepDistance` / scrub interval values: lower for faster seek.
/// - `minVelocityForMoving`: lower for more sensitive move-state detection.
struct CursorInputEngine {
    private(set) var state: CursorInputState = .idle
    private(set) var thresholds: CursorInputThresholds

    var smartPlaybackControlEnabled = true
    /// Best-effort hint from UI/app context. When true, click gating becomes stricter to avoid
    /// accidental playback toggles from gesture ambiguity.
    var playbackLikelyActive = false

    private var lastTimestamp: TimeInterval?
    private var touchBeganAt: TimeInterval = 0
    private var totalMovementSinceTouchBegan: CGFloat = 0
    private var smoothedSpeed: CGFloat = 0
    private var stableSince: TimeInterval?
    private var recentMovementSamples: [(timestamp: TimeInterval, distance: CGFloat)] = []
    private var clickSuppressedUntil: TimeInterval = 0
    private var scrubHorizontalAccumulator: CGFloat = 0
    private var lastScrubDispatchAt: TimeInterval = 0
    private var scrubWasActivatedInCurrentTouch = false
    /// Relative-mode virtual pointer position for policy/state decisions.
    /// We intentionally never reset this on click/tap.
    private var virtualPointerPosition: CGPoint = .zero

    init(thresholds: CursorInputThresholds = .init()) {
        self.thresholds = thresholds
    }

    mutating func updateThresholds(_ thresholds: CursorInputThresholds) {
        self.thresholds = thresholds
        reset()
    }

    mutating func reset() {
        state = .idle
        lastTimestamp = nil
        touchBeganAt = 0
        totalMovementSinceTouchBegan = 0
        smoothedSpeed = 0
        stableSince = nil
        recentMovementSamples.removeAll(keepingCapacity: true)
        scrubHorizontalAccumulator = 0
        lastScrubDispatchAt = 0
        scrubWasActivatedInCurrentTouch = false
        virtualPointerPosition = .zero
    }

    mutating func beginTouch(at timestamp: TimeInterval) -> [CursorInputOutput] {
        lastTimestamp = timestamp
        touchBeganAt = timestamp
        totalMovementSinceTouchBegan = 0
        smoothedSpeed = 0
        stableSince = timestamp
        recentMovementSamples.removeAll(keepingCapacity: true)
        scrubHorizontalAccumulator = 0
        scrubWasActivatedInCurrentTouch = false
        state = .clickPending
        return []
    }

    mutating func registerTap(at timestamp: TimeInterval) -> [CursorInputOutput] {
        guard canEmitClick(at: timestamp, fromTapGesture: true) else { return [] }
        state = .idle
        clickSuppressedUntil = timestamp + (thresholds.clickDebounceMs / 1_000.0)
        return [.click]
    }

    mutating func beginScrub(at timestamp: TimeInterval) -> [CursorInputOutput] {
        guard smartPlaybackControlEnabled else { return [] }
        guard state != .scrubbing else { return [] }
        guard totalMovementSinceTouchBegan <= thresholds.scrubActivationMovementAllowance else { return [] }
        guard state == .clickPending || state == .aiming else { return [] }
        scrubWasActivatedInCurrentTouch = true
        state = .scrubbing
        scrubHorizontalAccumulator = 0
        lastScrubDispatchAt = timestamp
        return [.scrubModeChanged(true)]
    }

    mutating func endScrub() -> [CursorInputOutput] {
        guard state == .scrubbing else { return [] }
        state = .idle
        scrubHorizontalAccumulator = 0
        return [.scrubModeChanged(false)]
    }

    mutating func endTouch(at timestamp: TimeInterval) -> [CursorInputOutput] {
        defer {
            state = .idle
            recentMovementSamples.removeAll(keepingCapacity: true)
            totalMovementSinceTouchBegan = 0
            smoothedSpeed = 0
            stableSince = nil
            touchBeganAt = 0
            lastTimestamp = timestamp
            scrubHorizontalAccumulator = 0
            scrubWasActivatedInCurrentTouch = false
        }

        if state == .scrubbing {
            clickSuppressedUntil = max(clickSuppressedUntil, timestamp + (thresholds.clickDebounceMs / 1_000.0))
            return [.scrubModeChanged(false)]
        }

        if scrubWasActivatedInCurrentTouch {
            clickSuppressedUntil = max(clickSuppressedUntil, timestamp + (thresholds.clickDebounceMs / 1_000.0))
        }
        // Touch-up from pan/drag should not auto-click.
        // We only click via explicit tap-intent to prevent accidental pause/select in playback apps.
        return []
    }

    mutating func updateMovement(rawDelta: CGPoint, transformedDelta: CGPoint, timestamp: TimeInterval) -> [CursorInputOutput] {
        ingestMovementSample(rawDelta: rawDelta, timestamp: timestamp)

        if state == .scrubbing {
            return scrubOutputs(for: rawDelta, timestamp: timestamp)
        }

        guard abs(transformedDelta.x) > 0.0001 || abs(transformedDelta.y) > 0.0001 else {
            return []
        }
        virtualPointerPosition.x += transformedDelta.x
        virtualPointerPosition.y += transformedDelta.y
        return [.pointerMove(CGSize(width: transformedDelta.x, height: transformedDelta.y))]
    }

    /// Tracks finger drift before pan recognition crosses UIKit's threshold.
    /// This protects click intent by recording subtle movement that would otherwise look like a tap.
    mutating func recordTouchDrift(delta: CGPoint, timestamp: TimeInterval) {
        ingestMovementSample(rawDelta: delta, timestamp: timestamp)
    }

    func pointerPosition() -> CGPoint {
        virtualPointerPosition
    }

    mutating func recenterPointerExplicitly() {
        virtualPointerPosition = .zero
    }

    private mutating func updateStateForMovement(distance: CGFloat, timestamp: TimeInterval) {
        let isStable = smoothedSpeed < thresholds.minVelocityForMoving && distance <= thresholds.maxRecentMovementForClick
        if isStable {
            if stableSince == nil {
                stableSince = timestamp
            }
        } else {
            stableSince = nil
        }

        if state == .scrubbing { return }

        if totalMovementSinceTouchBegan >= thresholds.dragTransitionDistance {
            state = .dragging
            return
        }

        if smoothedSpeed >= thresholds.minVelocityForMoving {
            state = .moving
            return
        }

        if totalMovementSinceTouchBegan > 0 {
            state = .aiming
        } else {
            state = .clickPending
        }
    }

    private func canEmitClick(at timestamp: TimeInterval, fromTapGesture: Bool) -> Bool {
        guard timestamp >= clickSuppressedUntil else { return false }
        guard state != .scrubbing else { return false }
        guard !scrubWasActivatedInCurrentTouch else { return false }

        let recentMovement = movementInWindow(at: timestamp)
        let stableDuration = max(0, timestamp - (stableSince ?? timestamp))
        let movementGate = totalMovementSinceTouchBegan <= thresholds.maxMovementForClick
            && recentMovement <= thresholds.maxRecentMovementForClick

        guard movementGate else { return false }

        if smartPlaybackControlEnabled && playbackLikelyActive {
            // In playback-like surfaces, prefer intentional dwell before select to avoid accidental
            // pause/overlay toggles from ambiguous swipe-vs-tap interactions.
            return stableDuration >= (thresholds.dwellTimeMs / 1_000.0)
        }

        if stableDuration >= (thresholds.dwellTimeMs / 1_000.0) {
            return true
        }

        // Tap recognizer can still click with almost-zero motion for fast "touch and lift".
        if fromTapGesture && totalMovementSinceTouchBegan <= thresholds.tapMovementAllowance {
            return true
        }

        return false
    }

    private func movementInWindow(at timestamp: TimeInterval) -> CGFloat {
        let windowStart = timestamp - (thresholds.recentMovementWindowMs / 1_000.0)
        return recentMovementSamples.reduce(CGFloat.zero) { partial, sample in
            sample.timestamp >= windowStart ? partial + sample.distance : partial
        }
    }

    private mutating func pruneRecentSamples(now: TimeInterval) {
        let cutoff = now - max(0.05, (thresholds.recentMovementWindowMs / 1_000.0) * 1.6)
        recentMovementSamples.removeAll { $0.timestamp < cutoff }
    }

    private mutating func frameDelta(for timestamp: TimeInterval) -> TimeInterval {
        defer { lastTimestamp = timestamp }
        guard let lastTimestamp else { return 1.0 / 120.0 }
        return min(max(timestamp - lastTimestamp, 1.0 / 360.0), 1.0 / 18.0)
    }

    private mutating func ingestMovementSample(rawDelta: CGPoint, timestamp: TimeInterval) {
        let dt = max(frameDelta(for: timestamp), 1.0 / 360.0)
        let movement = hypot(rawDelta.x, rawDelta.y)
        guard movement > 0.0001 else { return }

        totalMovementSinceTouchBegan += movement
        recentMovementSamples.append((timestamp, movement))
        pruneRecentSamples(now: timestamp)

        let rawSpeed = movement / dt
        let tau = max(0.001, thresholds.velocitySmoothingTauMs / 1_000.0)
        let alpha = 1 - exp(-dt / tau)
        smoothedSpeed += alpha * (rawSpeed - smoothedSpeed)
        updateStateForMovement(distance: movement, timestamp: timestamp)
    }

    private mutating func scrubOutputs(for rawDelta: CGPoint, timestamp: TimeInterval) -> [CursorInputOutput] {
        guard smartPlaybackControlEnabled else { return [] }

        let dt = max(frameDelta(for: timestamp), 1.0 / 240.0)
        let xSpeed = abs(rawDelta.x) / dt
        let normalizedSpeed = min(1, max(0, xSpeed / thresholds.scrubVelocityForMaxRate))
        let accel = pow(normalizedSpeed, thresholds.scrubAccelerationExponent)

        let stepDistance = max(
            thresholds.scrubStepDistance * (1 - (0.52 * accel)),
            thresholds.scrubStepDistance * 0.42
        )
        let intervalSlow = thresholds.scrubRepeatIntervalSlowMs / 1_000.0
        let intervalFast = thresholds.scrubRepeatIntervalFastMs / 1_000.0
        let dispatchInterval = max(intervalFast, intervalSlow - ((intervalSlow - intervalFast) * accel))

        scrubHorizontalAccumulator += rawDelta.x
        let elapsed = max(0, timestamp - lastScrubDispatchAt)
        let maxStepsFromDistance = Int(abs(scrubHorizontalAccumulator) / stepDistance)
        guard maxStepsFromDistance > 0 else { return [] }
        guard elapsed >= dispatchInterval else { return [] }

        let allowedByTime = max(1, Int(floor(elapsed / dispatchInterval)))
        let stepsToEmit = min(maxStepsFromDistance, allowedByTime)
        let direction: TVCommand = scrubHorizontalAccumulator > 0 ? .right : .left

        var outputs: [CursorInputOutput] = []
        outputs.reserveCapacity(stepsToEmit)
        for _ in 0 ..< stepsToEmit {
            outputs.append(.scrubStep(direction))
            scrubHorizontalAccumulator += scrubHorizontalAccumulator > 0 ? -stepDistance : stepDistance
        }
        lastScrubDispatchAt += dispatchInterval * Double(stepsToEmit)
        if lastScrubDispatchAt < timestamp - dispatchInterval {
            lastScrubDispatchAt = timestamp
        }
        return outputs
    }
}
