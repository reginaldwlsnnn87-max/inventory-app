import SwiftUI

struct EssentialsDockView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let isEnabled: Bool
    let supportsBack: Bool
    let supportsHome: Bool
    let supportsVolume: Bool
    let supportsPower: Bool
    let isMuted: Bool
    let activeCommandKeys: Set<String>
    let onBack: () -> Void
    let onHome: () -> Void
    let onPlayPause: () -> Void
    let onVolume: () -> Void
    let onPower: () -> Void
    let onControls: () -> Void
    let onSwipeUp: () -> Void

    private var isRegularLayout: Bool {
        horizontalSizeClass == .regular || UIDevice.current.userInterfaceIdiom == .pad
    }

    var body: some View {
        VStack(spacing: RemoteSpacing.xs) {
            HStack(spacing: RemoteSpacing.xs) {
                primaryDockButton(
                    "Back",
                    systemImage: "arrow.left",
                    enabled: supportsBack,
                    tone: .secondary,
                    isActive: activeCommandKeys.contains(TVCommand.back.rateLimitKey),
                    action: onBack
                )
                primaryDockButton(
                    "Home",
                    systemImage: "house",
                    enabled: supportsHome,
                    tone: .secondary,
                    isActive: activeCommandKeys.contains(TVCommand.home.rateLimitKey),
                    action: onHome
                )
                primaryDockButton(
                    "Play",
                    systemImage: "playpause.fill",
                    enabled: isEnabled,
                    tone: .utility,
                    isActive: activeCommandKeys.contains("play_pause") || activeCommandKeys.contains(TVCommand.select.rateLimitKey),
                    action: onPlayPause
                )
                primaryDockButton(
                    "Audio",
                    systemImage: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    enabled: supportsVolume,
                    tone: .utility,
                    isActive: isAudioActive,
                    action: onVolume
                )
            }

            HStack(spacing: RemoteSpacing.xs) {
                Button {
                    guard isEnabled else { return }
                    Haptics.commandOptimistic()
                    onControls()
                } label: {
                    Label("Controls", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: isRegularLayout ? 36 : 34)
                }
                .buttonStyle(RemoteButtonStyle(tone: .utility, cornerRadius: RemoteRadius.button))
                .disabled(!isEnabled)
                .opacity(isEnabled ? 1 : 0.44)
                if supportsPower {
                    utilityIconButton(
                        systemImage: "power",
                        enabled: supportsPower,
                        tone: .secondary,
                        isActive: activeCommandKeys.contains("power")
                            || activeCommandKeys.contains(TVCommand.powerOff.rateLimitKey)
                            || activeCommandKeys.contains(TVCommand.powerOn.rateLimitKey),
                        action: onPower
                    )
                }
            }
        }
        .padding(.horizontal, RemoteSpacing.xs)
        .padding(.vertical, isRegularLayout ? 10 : 8)
        .background(
            RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            RemoteTheme.surfaceMuted.opacity(0.18),
                            RemoteTheme.surfaceMuted.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.04), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .mask(
                            RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                        )
                }
                .overlay(
                    RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft.opacity(0.72), lineWidth: 1)
                )
        )
        .gesture(
            DragGesture(minimumDistance: 16)
                .onEnded { value in
                    guard value.translation.height < -24 else { return }
                    Haptics.tap()
                    onSwipeUp()
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityHint("Swipe up for controls and advanced actions.")
    }

    private var isAudioActive: Bool {
        activeCommandKeys.contains(TVCommand.volumeUp.rateLimitKey)
            || activeCommandKeys.contains(TVCommand.volumeDown.rateLimitKey)
            || activeCommandKeys.contains(TVCommand.setVolume(0).rateLimitKey)
            || activeCommandKeys.contains(TVCommand.mute(nil).rateLimitKey)
    }

    private func primaryDockButton(
        _ title: String,
        systemImage: String,
        enabled: Bool,
        tone: RemoteButtonTone,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard enabled else { return }
            Haptics.commandOptimistic()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: isRegularLayout ? 44 : 42)
        }
        .buttonStyle(RemoteButtonStyle(tone: tone, isActive: isActive, cornerRadius: RemoteRadius.button))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.44)
        .accessibilityLabel(title)
    }

    private func utilityIconButton(
        systemImage: String,
        enabled: Bool,
        tone: RemoteButtonTone,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard enabled else { return }
            Haptics.commandOptimistic()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: RemoteSizing.compactIconButton, height: isRegularLayout ? 38 : 36)
        }
        .buttonStyle(
            RemoteButtonStyle(
                tone: tone,
                isActive: isActive,
                cornerRadius: RemoteRadius.button,
                fillsWidth: false
            )
        )
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.44)
    }
}
