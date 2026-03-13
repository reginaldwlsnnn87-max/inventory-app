import SwiftUI

struct RemoteSurfaceView: View {
    let usesSwipeMode: Bool
    let isEnabled: Bool
    let showGestureHint: Bool
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let pointerInputMetrics: TVPointerInputMetrics
    let pointerTransportMetrics: TVPointerTransportMetrics
    let cursorProfile: TrackpadCursorProfile
    let isMuted: Bool
    let activeCommandKeys: Set<String>
    let supportsBack: Bool
    let supportsHome: Bool
    let supportsPower: Bool

    let onDirection: (TVCommand) -> Void
    let onSelect: () -> Void
    let onPointerDelta: (CGSize, TimeInterval) -> Void
    let onScrubCommand: (TVCommand) -> Void
    let onInputPipelineMetrics: (TVPointerInputMetrics) -> Void
    let onOpenModes: () -> Void

    let onBack: () -> Void
    let onHome: () -> Void
    let onPower: () -> Void
    let onVolumeDown: () -> Void
    let onVolumeUp: () -> Void
    let onMute: () -> Void
    let onPlayPause: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            TrackpadControl(
                usesSwipeMode: usesSwipeMode,
                isEnabled: isEnabled,
                showGestureHint: showGestureHint,
                smartPlaybackControlEnabled: smartPlaybackControlEnabled,
                playbackLikelyActive: playbackLikelyActive,
                interactionSurfaceKind: .navigation,
                pointerInputMetrics: pointerInputMetrics,
                pointerTransportMetrics: pointerTransportMetrics,
                cursorProfile: cursorProfile,
                showsDeveloperOverlay: false,
                onDirection: onDirection,
                onSelect: onSelect,
                onPointerDelta: onPointerDelta,
                onScrubCommand: onScrubCommand,
                onInputPipelineMetrics: onInputPipelineMetrics,
                onOpenModes: onOpenModes
            )

            ActionButtonRow(
                items: [
                    .init(
                        id: "surface.back",
                        title: "Back",
                        systemImage: "arrow.left",
                        isAccent: false,
                        isEnabled: isEnabled && supportsBack,
                        action: onBack
                    ),
                    .init(
                        id: "surface.home",
                        title: "Home",
                        systemImage: "house.fill",
                        isAccent: false,
                        isEnabled: isEnabled && supportsHome,
                        action: onHome
                    ),
                    .init(
                        id: "surface.power",
                        title: "Power",
                        systemImage: "power",
                        isAccent: true,
                        isEnabled: isEnabled && supportsPower,
                        action: onPower
                    )
                ]
            )

            MediaControlRow(
                isEnabled: isEnabled,
                isMuted: isMuted,
                activeCommandKeys: activeCommandKeys,
                onVolumeDown: onVolumeDown,
                onMute: onMute,
                onVolumeUp: onVolumeUp,
                onPlayPause: onPlayPause
            )
        }
    }
}
