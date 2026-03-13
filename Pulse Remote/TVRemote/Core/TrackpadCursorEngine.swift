import CoreGraphics
import Foundation

enum TrackpadCursorProfile: String, CaseIterable, Codable, Hashable, Identifiable {
    case precise
    case balanced
    case fast

    var id: String { rawValue }

    var title: String {
        switch self {
        case .precise:
            return "Precise"
        case .balanced:
            return "Balanced"
        case .fast:
            return "Fast"
        }
    }

    var tuning: TrackpadCursorEngine.Tuning {
        switch self {
        case .precise:
            return .init(
                lowSpeedSmoothingTimeConstant: 0.070,
                highSpeedSmoothingTimeConstant: 0.034,
                smoothingTransitionSpeed: 560,
                baseGain: 0.96,
                lowSpeedPrecisionGain: 0.62,
                precisionSpeedThreshold: 148,
                accelerationMidpoint: 620,
                maxAccelerationBoost: 2.10,
                accelerationExponent: 1.30,
                jitterDeltaThreshold: 0.26,
                jitterSpeedThreshold: 12
            )
        case .balanced:
            return .init(
                lowSpeedSmoothingTimeConstant: 0.054,
                highSpeedSmoothingTimeConstant: 0.022,
                smoothingTransitionSpeed: 610,
                baseGain: 1.02,
                lowSpeedPrecisionGain: 0.76,
                precisionSpeedThreshold: 122,
                accelerationMidpoint: 510,
                maxAccelerationBoost: 2.55,
                accelerationExponent: 1.24,
                jitterDeltaThreshold: 0.27,
                jitterSpeedThreshold: 13
            )
        case .fast:
            return .init(
                lowSpeedSmoothingTimeConstant: 0.048,
                highSpeedSmoothingTimeConstant: 0.020,
                smoothingTransitionSpeed: 720,
                baseGain: 1.06,
                lowSpeedPrecisionGain: 0.80,
                precisionSpeedThreshold: 116,
                accelerationMidpoint: 470,
                maxAccelerationBoost: 2.80,
                accelerationExponent: 1.24,
                jitterDeltaThreshold: 0.30,
                jitterSpeedThreshold: 16
            )
        }
    }
}

/// Converts raw pan deltas into low-latency cursor deltas with:
/// 1) velocity smoothing (EMA),
/// 2) a precision-first acceleration curve,
/// 3) a tiny jitter dead-zone.
///
/// Tune points:
/// - `lowSpeedSmoothingTimeConstant` / `highSpeedSmoothingTimeConstant`:
///   low speed prioritizes stability, high speed prioritizes low lag.
/// - `accelerationMidpoint` / `maxAccelerationBoost`: increase for faster long swipes.
/// - `precisionSpeedThreshold`: controls low-speed precision behavior.
final class TrackpadCursorEngine {
    struct Tuning {
        // Low-speed smoothing for anti-jitter. Higher than high-speed tau.
        var lowSpeedSmoothingTimeConstant: TimeInterval = 0.060
        // High-speed smoothing for responsiveness. Lower means less lag.
        var highSpeedSmoothingTimeConstant: TimeInterval = 0.025
        // Speed at which smoothing has mostly shifted to high-speed mode.
        var smoothingTransitionSpeed: CGFloat = 650

        // Base gain applied to all movement.
        var baseGain: CGFloat = 1.00
        // At very low speed we reduce gain for precision aiming.
        var lowSpeedPrecisionGain: CGFloat = 0.72
        // Speed where precision gain reaches neutral (1.0).
        var precisionSpeedThreshold: CGFloat = 130

        // Acceleration shape. Larger midpoint delays boost; lower boosts sooner.
        var accelerationMidpoint: CGFloat = 560
        var maxAccelerationBoost: CGFloat = 2.45
        var accelerationExponent: CGFloat = 1.28

        // Jitter suppression tuned to allow intentional micro-movements while filtering noise.
        var jitterDeltaThreshold: CGFloat = 0.28
        var jitterSpeedThreshold: CGFloat = 14
    }

    struct DebugSnapshot: Equatable {
        let rawSpeed: CGFloat
        let smoothedSpeed: CGFloat
        let smoothingAlpha: CGFloat
        let multiplier: CGFloat
        let effectiveDeltaMagnitude: CGFloat

        static let empty = DebugSnapshot(
            rawSpeed: 0,
            smoothedSpeed: 0,
            smoothingAlpha: 0,
            multiplier: 0,
            effectiveDeltaMagnitude: 0
        )
    }

    struct TransformOutput: Equatable {
        let delta: CGPoint
        let debug: DebugSnapshot
    }

    private(set) var tuning: Tuning
    private(set) var lastDebugSnapshot: DebugSnapshot = .empty
    private var lastTimestamp: TimeInterval?
    private var smoothedVelocity: CGPoint = .zero

    init(tuning: Tuning = .init()) {
        self.tuning = tuning
    }

    func updateTuning(_ tuning: Tuning) {
        self.tuning = tuning
        reset()
    }

    func reset() {
        lastTimestamp = nil
        smoothedVelocity = .zero
        lastDebugSnapshot = .empty
    }

    func transform(delta: CGPoint, timestamp: TimeInterval) -> CGPoint {
        transformWithSnapshot(delta: delta, timestamp: timestamp).delta
    }

    /// Returns transformed cursor movement plus a debug snapshot of the tuning
    /// currently applied. This keeps diagnostics testable and does not alter
    /// the hot-path behavior of movement output.
    func transformWithSnapshot(delta: CGPoint, timestamp: TimeInterval) -> TransformOutput {
        let rawMagnitude = hypot(delta.x, delta.y)
        guard rawMagnitude > 0.0001 else {
            lastDebugSnapshot = .empty
            return TransformOutput(delta: .zero, debug: .empty)
        }

        let dt = frameDelta(for: timestamp)
        let rawVelocity = CGPoint(x: delta.x / dt, y: delta.y / dt)
        let rawSpeed = hypot(rawVelocity.x, rawVelocity.y)
        let smoothingBlend = Self.normalizedProgress(value: rawSpeed, midpoint: tuning.smoothingTransitionSpeed)
        let tau = Self.interpolate(
            from: tuning.lowSpeedSmoothingTimeConstant,
            to: tuning.highSpeedSmoothingTimeConstant,
            t: smoothingBlend
        )
        let alpha = Self.smoothingAlpha(for: dt, tau: tau)

        smoothedVelocity.x += alpha * (rawVelocity.x - smoothedVelocity.x)
        smoothedVelocity.y += alpha * (rawVelocity.y - smoothedVelocity.y)

        let speed = hypot(smoothedVelocity.x, smoothedVelocity.y)
        if rawMagnitude < tuning.jitterDeltaThreshold && speed < tuning.jitterSpeedThreshold {
            let snapshot = DebugSnapshot(
                rawSpeed: rawSpeed,
                smoothedSpeed: speed,
                smoothingAlpha: alpha,
                multiplier: 0,
                effectiveDeltaMagnitude: 0
            )
            lastDebugSnapshot = snapshot
            return TransformOutput(delta: .zero, debug: snapshot)
        }

        // Precision first for small movement, then progressively accelerate as speed climbs.
        let precisionFactor = Self.precisionFactor(for: speed, tuning: tuning)
        let accelerationBoost = Self.accelerationBoost(for: speed, tuning: tuning)
        let multiplier = tuning.baseGain * precisionFactor * accelerationBoost

        let output = CGPoint(
            x: delta.x * multiplier,
            y: delta.y * multiplier
        )
        let snapshot = DebugSnapshot(
            rawSpeed: rawSpeed,
            smoothedSpeed: speed,
            smoothingAlpha: alpha,
            multiplier: multiplier,
            effectiveDeltaMagnitude: hypot(output.x, output.y)
        )
        lastDebugSnapshot = snapshot
        return TransformOutput(delta: output, debug: snapshot)
    }

    private func frameDelta(for timestamp: TimeInterval) -> CGFloat {
        defer { lastTimestamp = timestamp }
        guard let lastTimestamp else { return 1.0 / 120.0 }
        let raw = timestamp - lastTimestamp
        let clamped = min(max(raw, 1.0 / 360.0), 1.0 / 18.0)
        return CGFloat(clamped)
    }

    static func smoothingAlpha(for dt: CGFloat, tau: TimeInterval) -> CGFloat {
        let tau = max(0.001, tau)
        return 1 - exp(-dt / tau)
    }

    static func interpolate(from: CGFloat, to: CGFloat, t: CGFloat) -> CGFloat {
        let clamped = min(max(t, 0), 1)
        return from + ((to - from) * clamped)
    }

    static func interpolate(from: TimeInterval, to: TimeInterval, t: CGFloat) -> TimeInterval {
        let clamped = min(max(Double(t), 0), 1)
        return from + ((to - from) * clamped)
    }

    static func normalizedProgress(value: CGFloat, midpoint: CGFloat) -> CGFloat {
        let safeMidpoint = max(1.0, midpoint)
        return value / (value + safeMidpoint)
    }

    static func precisionFactor(for speed: CGFloat, tuning: Tuning) -> CGFloat {
        let normalizedPrecision = min(max(speed / max(1.0, tuning.precisionSpeedThreshold), 0), 1)
        return interpolate(
            from: tuning.lowSpeedPrecisionGain,
            to: 1.0,
            t: normalizedPrecision
        )
    }

    static func accelerationBoost(for speed: CGFloat, tuning: Tuning) -> CGFloat {
        let accelProgress = normalizedProgress(value: speed, midpoint: tuning.accelerationMidpoint)
        return 1 + (tuning.maxAccelerationBoost * pow(accelProgress, tuning.accelerationExponent))
    }
}
