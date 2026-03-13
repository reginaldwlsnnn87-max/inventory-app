import Foundation
import CoreGraphics

/// Adaptive scrub mapper used by playback controls.
/// Converts gesture velocity + touch count into command bursts.
/// Tune `Tuning` constants to change sensitivity without rewriting gesture code.
struct ScrubEngine {
    struct Tuning: Equatable {
        var lowVelocityThreshold: CGFloat = 220
        var highVelocityThreshold: CGFloat = 760
        var chapterJumpTouchCount = 2
        var maxBurstCount = 4
    }

    enum ScrubAction: Equatable {
        case frameStep(TVCommand)
        case jump10s(TVCommand)
        case jump30s(TVCommand)
    }

    let tuning: Tuning

    init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    func action(for velocityX: CGFloat, touchCount: Int) -> ScrubAction? {
        guard abs(velocityX) > 5 else { return nil }

        let direction: TVCommand = velocityX < 0 ? .left : .right

        if touchCount >= tuning.chapterJumpTouchCount {
            return .jump30s(direction)
        }

        let speed = abs(velocityX)
        if speed < tuning.lowVelocityThreshold {
            return .frameStep(direction)
        }

        if speed < tuning.highVelocityThreshold {
            return .jump10s(direction)
        }

        return .jump30s(direction)
    }

    func commandBurst(for action: ScrubAction) -> [TVCommand] {
        switch action {
        case let .frameStep(direction):
            return [direction]
        case let .jump10s(direction):
            return Array(repeating: direction, count: 2)
        case let .jump30s(direction):
            return Array(repeating: direction, count: 4)
        }
    }

    func burstCount(for velocityX: CGFloat, touchCount: Int) -> Int {
        guard let action = action(for: velocityX, touchCount: touchCount) else { return 0 }
        return min(commandBurst(for: action).count, tuning.maxBurstCount)
    }
}
