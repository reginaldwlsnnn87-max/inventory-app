import Foundation
import UIKit

@MainActor
final class HapticManager {
    private var lastCursorHoverAt = Date.distantPast
    private let hoverCooldown: TimeInterval

    init(hoverCooldown: TimeInterval = 0.08) {
        self.hoverCooldown = hoverCooldown
    }

    func cursorHover() {
        let now = Date()
        guard now.timeIntervalSince(lastCursorHoverAt) >= hoverCooldown else { return }
        lastCursorHoverAt = now

        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.4)
    }

    func selection() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.72)
    }

    func modeChange() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.58)
    }

    func reconnectSuccess() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }
}
