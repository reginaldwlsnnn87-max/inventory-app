import SwiftUI

struct LivePreviewBannerView: View {
    let preview: LivePreviewState

    var body: some View {
        HStack(spacing: 10) {
            previewIcon

            VStack(alignment: .leading, spacing: 1) {
                Text(preview.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .lineLimit(1)
                Text(preview.subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Text("Live")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(RemoteTheme.surfaceMuted)
                )
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var previewIcon: some View {
        switch preview.content {
        case .disconnected:
            Image(systemName: "tv.slash")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(RemoteTheme.textSecondary)
        case let .appIcon(symbol):
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RemoteTheme.textPrimary)
        case let .placeholder(message):
            Image(systemName: "sparkles.tv")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RemoteTheme.textPrimary)
                .accessibilityLabel(message)
        }
    }
}
