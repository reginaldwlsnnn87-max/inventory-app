import CoreGraphics
import Foundation

enum TrackpadScrollSurfaceKind: String, CaseIterable, Equatable, Sendable {
    case navigation
    case browsing
    case guide
    case playback

    var title: String {
        switch self {
        case .navigation:
            return "Navigation Surface"
        case .browsing:
            return "Browse Surface"
        case .guide:
            return "Guide Surface"
        case .playback:
            return "Playback Surface"
        }
    }

    var subtitle: String {
        switch self {
        case .navigation:
            return "Balanced cursor and navigation"
        case .browsing:
            return "Faster browsing with lighter scroll activation"
        case .guide:
            return "Guide-first scrolling with stronger directional stepping"
        case .playback:
            return "Deliberate gestures to avoid accidental playback changes"
        }
    }

    var scrollConfiguration: TrackpadScrollEngine.Configuration {
        switch self {
        case .navigation:
            return .init()
        case .browsing:
            return .init(
                activationDistance: 9,
                axisLockRatio: 1.12,
                preciseStepDistance: 24,
                fastStepDistance: 13,
                maxSpeedForFastStep: 2_000,
                momentumVelocityThreshold: 780,
                maximumMomentumSteps: 5,
                momentumBaseIntervalMs: 44,
                momentumDecayIntervalMs: 18
            )
        case .guide:
            return .init(
                activationDistance: 10,
                axisLockRatio: 1.18,
                preciseStepDistance: 20,
                fastStepDistance: 12,
                maxSpeedForFastStep: 2_050,
                momentumVelocityThreshold: 740,
                maximumMomentumSteps: 5,
                momentumBaseIntervalMs: 42,
                momentumDecayIntervalMs: 18
            )
        case .playback:
            return .init(
                activationDistance: 14,
                axisLockRatio: 1.24,
                preciseStepDistance: 30,
                fastStepDistance: 18,
                maxSpeedForFastStep: 1_750,
                momentumVelocityThreshold: 1_120,
                maximumMomentumSteps: 2,
                momentumBaseIntervalMs: 54,
                momentumDecayIntervalMs: 26
            )
        }
    }
}

/// Maps two-finger pan input into deterministic directional scroll commands.
///
/// Why this exists:
/// - webOS does not expose a universal native scrolling API across apps; the most reliable
///   fallback is repeated directional commands.
/// - A premium touch surface still needs scroll to feel intentional, so we add axis-locking,
///   adaptive step spacing, and bounded flick momentum instead of a raw translation threshold.
///
/// Tuning:
/// - `activationDistance`: raise to reduce accidental scroll activation.
/// - `axisLockRatio`: raise to require more dominant movement before choosing an axis.
/// - `preciseStepDistance` / `fastStepDistance`: lower for more aggressive scroll stepping.
/// - `momentumVelocityThreshold` / `maximumMomentumSteps`: raise to make flick momentum rarer.
struct TrackpadScrollEngine {
    enum Axis: Equatable, Sendable {
        case horizontal
        case vertical

        var label: String {
            switch self {
            case .horizontal:
                return "Horizontal"
            case .vertical:
                return "Vertical"
            }
        }
    }

    struct Configuration: Equatable, Sendable {
        var activationDistance: CGFloat = 10
        var axisLockRatio: CGFloat = 1.16
        var preciseStepDistance: CGFloat = 26
        var fastStepDistance: CGFloat = 15
        var maxSpeedForFastStep: CGFloat = 1_900
        var momentumVelocityThreshold: CGFloat = 900
        var maximumMomentumSteps: Int = 4
        var momentumBaseIntervalMs: Double = 48
        var momentumDecayIntervalMs: Double = 22
    }

    struct ScheduledCommand: Equatable, Sendable {
        let command: TVCommand
        let delayMs: Double
    }

    struct UpdateResult: Equatable, Sendable {
        let commands: [TVCommand]
        let lockedAxis: Axis?
        let axisJustLocked: Axis?

        static let none = UpdateResult(commands: [], lockedAxis: nil, axisJustLocked: nil)
    }

    struct EndResult: Equatable, Sendable {
        let immediateCommands: [TVCommand]
        let momentumCommands: [ScheduledCommand]

        static let none = EndResult(immediateCommands: [], momentumCommands: [])
    }

    private(set) var configuration: Configuration
    private(set) var lockedAxis: Axis?
    private var axisAccumulator: CGFloat = 0

    init(configuration: Configuration = .init()) {
        self.configuration = configuration
    }

    mutating func updateConfiguration(_ configuration: Configuration) {
        self.configuration = configuration
        reset()
    }

    mutating func beginGesture() {
        reset()
    }

    mutating func update(delta: CGPoint, velocity: CGPoint) -> UpdateResult {
        guard abs(delta.x) > 0.0001 || abs(delta.y) > 0.0001 else { return .none }

        let previousAxis = lockedAxis
        if lockedAxis == nil {
            lockedAxis = resolveAxis(delta: delta)
        }

        guard let axis = lockedAxis else { return .none }
        let primaryDelta = axis == .vertical ? delta.y : delta.x
        let primarySpeed = abs(axis == .vertical ? velocity.y : velocity.x)
        let stepDistance = stepDistance(for: primarySpeed)
        axisAccumulator += primaryDelta

        var commands: [TVCommand] = []
        while abs(axisAccumulator) >= stepDistance {
            let command = command(for: axisAccumulator.sign == .minus ? -1 : 1, axis: axis)
            commands.append(command)
            axisAccumulator += axisAccumulator.sign == .minus ? stepDistance : -stepDistance
        }
        return UpdateResult(
            commands: commands,
            lockedAxis: axis,
            axisJustLocked: previousAxis == nil ? axis : nil
        )
    }

    mutating func endGesture(velocity: CGPoint) -> EndResult {
        guard let axis = lockedAxis else {
            reset()
            return .none
        }

        let primaryVelocity = axis == .vertical ? velocity.y : velocity.x
        let primarySpeed = abs(primaryVelocity)
        let direction = primaryVelocity.sign == .minus ? -1 : 1
        let immediateCommands: [TVCommand] = []

        guard primarySpeed >= configuration.momentumVelocityThreshold else {
            reset()
            return EndResult(immediateCommands: immediateCommands, momentumCommands: [])
        }

        let momentumRange = max(1, configuration.maxSpeedForFastStep - configuration.momentumVelocityThreshold)
        let normalized = min(
            1,
            max(0, (primarySpeed - configuration.momentumVelocityThreshold) / momentumRange)
        )
        let steps = max(
            1,
            min(
                configuration.maximumMomentumSteps,
                1 + Int((CGFloat(configuration.maximumMomentumSteps - 1) * normalized).rounded())
            )
        )

        let command = command(for: direction, axis: axis)
        let momentumCommands = (0 ..< steps).map { index in
            ScheduledCommand(
                command: command,
                delayMs: configuration.momentumBaseIntervalMs + (Double(index) * configuration.momentumDecayIntervalMs)
            )
        }
        reset()
        return EndResult(immediateCommands: immediateCommands, momentumCommands: momentumCommands)
    }

    private mutating func reset() {
        lockedAxis = nil
        axisAccumulator = 0
    }

    private func resolveAxis(delta: CGPoint) -> Axis? {
        let absX = abs(delta.x)
        let absY = abs(delta.y)
        guard max(absX, absY) >= configuration.activationDistance else { return nil }

        if absX > absY * configuration.axisLockRatio {
            return .horizontal
        }

        if absY > absX * configuration.axisLockRatio {
            return .vertical
        }

        return nil
    }

    private func stepDistance(for speed: CGFloat) -> CGFloat {
        let normalized = min(1, max(0, speed / max(1, configuration.maxSpeedForFastStep)))
        return configuration.preciseStepDistance - ((configuration.preciseStepDistance - configuration.fastStepDistance) * normalized)
    }

    private func command(for direction: Int, axis: Axis) -> TVCommand {
        switch (axis, direction) {
        case (.vertical, let value) where value < 0:
            return .up
        case (.vertical, _):
            return .down
        case (.horizontal, let value) where value < 0:
            return .left
        case (.horizontal, _):
            return .right
        }
    }
}
