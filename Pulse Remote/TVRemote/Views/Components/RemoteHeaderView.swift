import SwiftUI

struct RemoteHeaderView: View {
    let deviceName: String
    let statusText: String
    let statusColor: Color
    let appAccessory: AnyView?
    let isEnhanceStyle: Bool
    let onDetailsTap: () -> Void
    let onMoreTap: () -> Void
    let onDiagnosticsLongPress: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(deviceName)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(statusText)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if let appAccessory {
                appAccessory
            }

            Button {
                onMoreTap()
            } label: {
                Image(systemName: isEnhanceStyle ? "sparkles" : "ellipsis.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isEnhanceStyle ? "Enhance controls" : "More controls")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.95))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
}
