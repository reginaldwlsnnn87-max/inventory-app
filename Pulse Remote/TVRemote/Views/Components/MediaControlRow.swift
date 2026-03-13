import SwiftUI

struct MediaControlRow: View {
    let isEnabled: Bool
    let isMuted: Bool
    let activeCommandKeys: Set<String>
    let onVolumeDown: () -> Void
    let onMute: () -> Void
    let onVolumeUp: () -> Void
    let onPlayPause: () -> Void

    var body: some View {
        ActionButtonRow(items: [
            .init(
                id: "media.vol_down",
                title: "Vol -",
                systemImage: "speaker.minus.fill",
                tone: .utility,
                isEnabled: isEnabled,
                action: onVolumeDown
            ),
            .init(
                id: "media.play_pause",
                title: "Play",
                systemImage: "playpause.fill",
                tone: activeCommandKeys.contains("play_pause") ? .utility : .secondary,
                isEnabled: isEnabled,
                action: onPlayPause
            ),
            .init(
                id: "media.mute",
                title: isMuted ? "Unmute" : "Mute",
                systemImage: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                tone: isMuted ? .primary : .utility,
                isEnabled: isEnabled,
                action: onMute
            ),
            .init(
                id: "media.vol_up",
                title: "Vol +",
                systemImage: "speaker.plus.fill",
                tone: .utility,
                isEnabled: isEnabled,
                action: onVolumeUp
            )
        ])
    }
}
