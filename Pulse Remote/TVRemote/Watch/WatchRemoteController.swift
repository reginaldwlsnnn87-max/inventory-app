import Foundation

@MainActor
final class WatchRemoteController {
    private let sendCommand: @MainActor (TVCommand) async -> Bool

    init(sendCommand: @escaping @MainActor (TVCommand) async -> Bool) {
        self.sendCommand = sendCommand
    }

    func sendDPad(_ command: TVCommand) async -> Bool {
        switch command {
        case .up, .down, .left, .right, .select, .back, .home:
            return await sendCommand(command)
        default:
            return false
        }
    }

    func togglePlayPause() async -> Bool {
        await sendCommand(.select)
    }

    func toggleMute() async -> Bool {
        await sendCommand(.mute(nil))
    }

    func runScene(_ scene: TVSmartScene, run: @escaping @MainActor (TVSmartScene) -> Void) {
        run(scene)
    }
}
