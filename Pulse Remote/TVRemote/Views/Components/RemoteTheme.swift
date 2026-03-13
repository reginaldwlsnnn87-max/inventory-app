import SwiftUI

enum RemoteTheme {
    static let backgroundTop = Color(red: 0.04, green: 0.05, blue: 0.08)
    static let backgroundMid = Color(red: 0.06, green: 0.08, blue: 0.13)
    static let backgroundBottom = Color(red: 0.015, green: 0.025, blue: 0.045)
    static let background = LinearGradient(
        colors: [backgroundTop, backgroundMid, backgroundBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let card = Color(red: 0.13, green: 0.15, blue: 0.22).opacity(0.88)
    static let cardStrong = Color(red: 0.16, green: 0.18, blue: 0.26).opacity(0.92)
    static let surface = Color(red: 0.18, green: 0.21, blue: 0.30).opacity(0.90)
    static let surfaceMuted = Color(red: 0.16, green: 0.19, blue: 0.28).opacity(0.78)
    static let surfaceRaised = Color(red: 0.21, green: 0.24, blue: 0.34).opacity(0.94)
    static let heroFieldTop = Color(red: 0.24, green: 0.27, blue: 0.37).opacity(0.88)
    static let heroFieldBottom = Color(red: 0.12, green: 0.15, blue: 0.23).opacity(0.96)
    static let heroFieldCore = Color.white.opacity(0.07)
    static let key = Color(red: 0.20, green: 0.23, blue: 0.31)
    static let keySoft = Color(red: 0.23, green: 0.26, blue: 0.35).opacity(0.92)

    static let glassTop = Color.white.opacity(0.11)
    static let glassBottom = Color.white.opacity(0.03)
    static let keyTop = Color.white.opacity(0.16)
    static let keyBottom = Color.white.opacity(0.06)

    static let accent = Color(red: 0.79, green: 0.16, blue: 0.31)
    static let accentTop = Color(red: 0.88, green: 0.25, blue: 0.40)
    static let accentBottom = Color(red: 0.67, green: 0.11, blue: 0.27)
    static let accentSoft = Color(red: 0.98, green: 0.67, blue: 0.74)
    static let accentGlow = Color(red: 0.95, green: 0.32, blue: 0.49)

    static let stroke = Color.white.opacity(0.17)
    static let strokeSoft = Color.white.opacity(0.11)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.80)
    static let textTertiary = Color.white.opacity(0.60)
}

enum RemoteSpacing {
    static let xxs: CGFloat = 6
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

enum RemoteRadius {
    static let button: CGFloat = 12
    static let control: CGFloat = 16
    static let card: CGFloat = 20
    static let panel: CGFloat = 24
}

enum RemoteSizing {
    static let controlButtonHeight: CGFloat = 48
    static let compactIconButton: CGFloat = 34
    static let compactHeaderAction: CGFloat = 34
    static let heroSurfaceHeight: CGFloat = 286
}

enum RemoteMotion {
    static let quickTap = Animation.easeOut(duration: 0.14)
    static let pressed = Animation.spring(response: 0.2, dampingFraction: 0.84)
    static let denseControl = Animation.spring(response: 0.24, dampingFraction: 0.82)
    static let cardTransition = Animation.spring(response: 0.32, dampingFraction: 0.88)
    static let modeTransition = Animation.spring(response: 0.28, dampingFraction: 0.86)
    static let statusPulse = Animation.easeInOut(duration: 1.05)
    static let ambientPulse = Animation.easeInOut(duration: 0.9)
}

extension TVConnectionState {
    var statusColor: Color {
        switch self {
        case .connected:
            return Color(red: 0.46, green: 0.89, blue: 0.70)
        case .scanning, .pairing, .reconnecting:
            return Color(red: 0.96, green: 0.73, blue: 0.39)
        case .failed:
            return Color(red: 0.95, green: 0.42, blue: 0.48)
        case .idle, .discovered:
            return Color.white.opacity(0.42)
        }
    }
}

enum RemoteButtonTone {
    case primary
    case secondary
    case utility
}

struct RemoteButtonStyle: ButtonStyle {
    let tone: RemoteButtonTone
    var isActive: Bool = false
    var cornerRadius: CGFloat = RemoteRadius.button
    var fillsWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        Group {
            if fillsWidth {
                configuration.label
                    .frame(maxWidth: .infinity)
            } else {
                configuration.label
            }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, RemoteSpacing.xs)
        .padding(.vertical, RemoteSpacing.xs)
        .background(background)
        .scaleEffect(configuration.isPressed ? 0.975 : (isActive ? 1.01 : 1))
        .brightness(configuration.isPressed ? -0.04 : 0)
        .animation(RemoteMotion.pressed, value: configuration.isPressed)
        .animation(RemoteMotion.quickTap, value: isActive)
    }

    private var foreground: Color {
        switch tone {
        case .primary:
            return RemoteTheme.textPrimary
        case .secondary:
            return RemoteTheme.textPrimary
        case .utility:
            return RemoteTheme.textSecondary
        }
    }

    @ViewBuilder
    private var background: some View {
        switch tone {
        case .primary:
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [RemoteTheme.accentTop.opacity(0.70), RemoteTheme.accentBottom.opacity(0.70)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                )
                .shadow(
                    color: RemoteTheme.accentBottom.opacity(isActive ? 0.30 : 0.18),
                    radius: isActive ? 9 : 5,
                    x: 0,
                    y: isActive ? 5 : 3
                )
        case .secondary:
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(RemoteTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
                )
        case .utility:
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(RemoteTheme.surfaceMuted)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
                )
        }
    }
}

struct RemotePressFeedbackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.972 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(RemoteMotion.pressed, value: configuration.isPressed)
    }
}
