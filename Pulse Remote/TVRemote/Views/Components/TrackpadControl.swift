import SwiftUI

struct TrackpadControl: View {
    let usesSwipeMode: Bool
    let isEnabled: Bool
    let showGestureHint: Bool
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let pointerInputMetrics: TVPointerInputMetrics
    let pointerTransportMetrics: TVPointerTransportMetrics
    let cursorProfile: TrackpadCursorProfile
    let showsDeveloperOverlay: Bool
    let onDirection: (TVCommand) -> Void
    let onSelect: () -> Void
    let onPointerDelta: (CGSize, TimeInterval) -> Void
    let onScrubCommand: (TVCommand) -> Void
    let onInputPipelineMetrics: (TVPointerInputMetrics) -> Void
    let onOpenModes: () -> Void

    var body: some View {
        HeroGestureSurfaceView(
            usesSwipeMode: usesSwipeMode,
            isEnabled: isEnabled,
            showGestureHint: showGestureHint,
            smartPlaybackControlEnabled: smartPlaybackControlEnabled,
            playbackLikelyActive: playbackLikelyActive,
            pointerInputMetrics: pointerInputMetrics,
            pointerTransportMetrics: pointerTransportMetrics,
            onDirection: onDirection,
            onSelect: onSelect,
            onPointerDelta: onPointerDelta,
            onScrubCommand: onScrubCommand,
            onInputPipelineMetrics: onInputPipelineMetrics,
            cursorProfile: cursorProfile,
            showsDeveloperOverlay: showsDeveloperOverlay,
            onOpenModes: onOpenModes
        )
    }
}
