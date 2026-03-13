import Foundation
import Combine

@MainActor
final class WatchTakeoverManager: ObservableObject {
    enum ControlPath: Equatable {
        case phoneRelay
        case directTV
    }

    @Published private(set) var shouldPromptTakeover = false
    @Published private(set) var activePath: ControlPath = .phoneRelay

    func updateConnectionState(_ state: TVConnectionState) {
        switch state {
        case .connected:
            shouldPromptTakeover = false
            activePath = .phoneRelay
        case .failed, .idle:
            shouldPromptTakeover = true
        case .pairing, .reconnecting, .scanning, .discovered:
            break
        }
    }

    func acceptTakeover(preferDirectTV: Bool) {
        shouldPromptTakeover = false
        activePath = preferDirectTV ? .directTV : .phoneRelay
    }

    func dismissTakeoverPrompt() {
        shouldPromptTakeover = false
    }
}
