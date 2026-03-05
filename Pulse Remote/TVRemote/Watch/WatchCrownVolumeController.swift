import Foundation
import Combine

#if os(watchOS)
import SwiftUI
import WatchKit
#endif

@MainActor
final class WatchCrownVolumeController: ObservableObject {
    @Published private(set) var level: Double = 0.5

    private let sendVolumeUp: @MainActor () async -> Bool
    private let sendVolumeDown: @MainActor () async -> Bool

    init(
        sendVolumeUp: @escaping @MainActor () async -> Bool,
        sendVolumeDown: @escaping @MainActor () async -> Bool
    ) {
        self.sendVolumeUp = sendVolumeUp
        self.sendVolumeDown = sendVolumeDown
    }

    func crownDidRotate(delta: Double) {
        guard abs(delta) >= 0.02 else { return }

        Task {
            if delta > 0 {
                _ = await sendVolumeUp()
            } else {
                _ = await sendVolumeDown()
            }
            #if os(watchOS)
            WKInterfaceDevice.current().play(.click)
            #endif
        }

        level = min(max(level + delta, 0), 1)
    }
}
