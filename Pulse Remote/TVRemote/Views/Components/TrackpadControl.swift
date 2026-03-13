import SwiftUI

struct TrackpadControl: View {
    let usesSwipeMode: Bool
    let isEnabled: Bool
    let showGestureHint: Bool
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let interactionSurfaceKind: TrackpadScrollSurfaceKind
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
        VStack(spacing: RemoteSpacing.sm) {
            HStack(spacing: RemoteSpacing.xs) {
                Label {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(usesSwipeMode ? interactionSurfaceKind.title : "Directional Compass")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textPrimary)
                        Text(usesSwipeMode ? interactionSurfaceKind.subtitle : "Focused navigation control")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(RemoteTheme.textTertiary)
                    }
                } icon: {
                    Image(systemName: usesSwipeMode ? "hand.draw.fill" : "circle.grid.cross.up.filled")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(RemoteTheme.accentSoft)
                        .frame(width: 24, height: 24)
                        .background(
                            Circle()
                                .fill(RemoteTheme.surfaceRaised.opacity(0.78))
                        )
                }

                Spacer(minLength: 0)

                Button {
                    Haptics.tap()
                    onOpenModes()
                } label: {
                    Label("Modes", systemImage: "square.grid.2x2")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .buttonStyle(
                    RemoteButtonStyle(
                        tone: .utility,
                        cornerRadius: RemoteRadius.button,
                        fillsWidth: false
                    )
                )
                .disabled(!isEnabled)
                .opacity(isEnabled ? 1 : 0.5)
            }
            .padding(.horizontal, RemoteSpacing.xs)

            HeroGestureSurfaceView(
                usesSwipeMode: usesSwipeMode,
                isEnabled: isEnabled,
                showGestureHint: showGestureHint,
                smartPlaybackControlEnabled: smartPlaybackControlEnabled,
                playbackLikelyActive: playbackLikelyActive,
                interactionSurfaceKind: interactionSurfaceKind,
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
}
