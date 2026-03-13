import SwiftUI

struct RemoteHeaderView: View {
    let deviceName: String
    let statusText: String
    let statusColor: Color
    let activitySummary: String?
    let appAccessory: AnyView?
    let isCompactLayout: Bool
    let isRegularLayout: Bool
    let onDetailsTap: () -> Void
    let onControlsTap: () -> Void
    let onDiagnosticsLongPress: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: isCompactLayout ? 5 : 6) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(deviceName)
                        .font(.system(size: isRegularLayout ? 20 : (isCompactLayout ? 18 : 19), weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 6, height: 6)
                        Text(statusText)
                            .font(.system(size: isCompactLayout ? 10 : 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: RemoteSpacing.xs)

                headerAccessoryCluster
            }

            if let activitySummary, !activitySummary.isEmpty {
                Text(activitySummary)
                    .font(.system(size: isCompactLayout ? 9 : 10, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textTertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, isCompactLayout ? 12 : 14)
        .padding(.vertical, isCompactLayout ? 9 : 10)
        .background(
            RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            RemoteTheme.surfaceMuted.opacity(isRegularLayout ? 0.16 : 0.18),
                            RemoteTheme.surfaceMuted.opacity(0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.05), .clear],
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
        .contentShape(RoundedRectangle(cornerRadius: RemoteRadius.card, style: .continuous))
        .onTapGesture(perform: onDetailsTap)
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.65)
                .onEnded { _ in
                    onDiagnosticsLongPress()
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(deviceName), \(statusText). Tap for device details. Long press for diagnostics.")
    }

    @ViewBuilder
    private var headerAccessoryCluster: some View {
        HStack(spacing: 8) {
            if let appAccessory {
                appAccessory
            }

            Button {
                onControlsTap()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .bold))
                    .frame(
                        width: isCompactLayout ? 32 : RemoteSizing.compactHeaderAction,
                        height: isCompactLayout ? 32 : RemoteSizing.compactHeaderAction
                    )
            }
            .buttonStyle(RemoteButtonStyle(tone: .utility, cornerRadius: 14, fillsWidth: false))
            .accessibilityLabel("Open controls")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(RemoteTheme.surfaceMuted.opacity(0.20))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft.opacity(0.70), lineWidth: 1)
                )
        )
    }
}
