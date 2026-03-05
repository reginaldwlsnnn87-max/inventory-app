import SwiftUI

struct EssentialsDockView: View {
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
    let onMore: () -> Void
    let onSwipeUp: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            dockButton(
                "Back",
                systemImage: "arrow.left",
                enabled: supportsBack,
                isActive: activeCommandKeys.contains(TVCommand.back.rateLimitKey),
                action: onBack
            )
            dockButton(
                "Home",
                systemImage: "house",
                enabled: supportsHome,
                isActive: activeCommandKeys.contains(TVCommand.home.rateLimitKey),
                action: onHome
            )
            dockButton(
                "Play",
                systemImage: "playpause.fill",
                enabled: isEnabled,
                isActive: activeCommandKeys.contains("play_pause")
                    || activeCommandKeys.contains(TVCommand.select.rateLimitKey),
                action: onPlayPause
            )
            dockButton(
                "Audio",
                systemImage: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                enabled: supportsVolume,
                isActive: isAudioActive,
                action: onVolume
            )

            smallDockButton(
                systemImage: "power",
                enabled: supportsPower,
                accent: true,
                isActive: activeCommandKeys.contains("power")
                    || activeCommandKeys.contains(TVCommand.powerOff.rateLimitKey)
                    || activeCommandKeys.contains(TVCommand.powerOn.rateLimitKey),
                action: onPower
            )
            smallDockButton(
                systemImage: "ellipsis",
                enabled: isEnabled,
                accent: false,
                isActive: false,
                action: onMore
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.23), radius: 12, x: 0, y: 7)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 18)
                .onEnded { value in
                    guard value.translation.height < -28 else { return }
                    Haptics.tap()
                    onSwipeUp()
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityHint("Swipe up for more controls.")
    }

    private var isAudioActive: Bool {
        activeCommandKeys.contains(TVCommand.volumeUp.rateLimitKey)
            || activeCommandKeys.contains(TVCommand.volumeDown.rateLimitKey)
            || activeCommandKeys.contains(TVCommand.setVolume(0).rateLimitKey)
            || activeCommandKeys.contains(TVCommand.mute(nil).rateLimitKey)
    }

    private func dockButton(
        _ title: String,
        systemImage: String,
        enabled: Bool,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard enabled else { return }
            Haptics.commandOptimistic()
            action()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(EssentialsDockPrimaryButtonStyle(isActive: isActive))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.46)
        .accessibilityLabel(title)
    }

    private func smallDockButton(
        systemImage: String,
        enabled: Bool,
        accent: Bool,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard enabled else { return }
            Haptics.commandOptimistic()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .frame(width: 38, height: 38)
        }
        .buttonStyle(
            accent
                ? AnyButtonStyle(EssentialsDockAccentCircleStyle(isActive: isActive))
                : AnyButtonStyle(EssentialsDockCircleStyle(isActive: isActive))
        )
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.46)
    }
}

private struct EssentialsDockPrimaryButtonStyle: ButtonStyle {
    let isActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(RemoteTheme.key.opacity(isActive ? 1.0 : 0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                isActive ? RemoteTheme.accentSoft.opacity(0.44) : Color.white.opacity(0.20),
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: isActive ? RemoteTheme.accentBottom.opacity(0.18) : .clear,
                        radius: isActive ? 6 : 0,
                        x: 0,
                        y: isActive ? 3 : 0
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.975 : (isActive ? 1.01 : 1))
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.16), value: isActive)
    }
}

private struct EssentialsDockCircleStyle: ButtonStyle {
    let isActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textSecondary)
            .background(
                Circle()
                    .fill(RemoteTheme.key.opacity(isActive ? 1.0 : 0.95))
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isActive ? RemoteTheme.accentSoft.opacity(0.40) : Color.white.opacity(0.20),
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: isActive ? RemoteTheme.accentBottom.opacity(0.18) : .clear,
                        radius: isActive ? 6 : 0,
                        x: 0,
                        y: isActive ? 3 : 0
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.96 : (isActive ? 1.02 : 1))
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.16), value: isActive)
    }
}

private struct EssentialsDockAccentCircleStyle: ButtonStyle {
    let isActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop.opacity(0.75), RemoteTheme.accentBottom.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    )
                    .shadow(
                        color: RemoteTheme.accentBottom.opacity(isActive ? 0.32 : 0.18),
                        radius: isActive ? 9 : 6,
                        x: 0,
                        y: isActive ? 4 : 2
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.96 : (isActive ? 1.03 : 1))
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.16), value: isActive)
    }
}

private struct AnyButtonStyle: ButtonStyle {
    private let makeBodyClosure: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        makeBodyClosure = { configuration in
            AnyView(style.makeBody(configuration: configuration))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyClosure(configuration)
    }
}
