import SwiftUI

struct LivePreviewBannerView: View {
    let preview: LivePreviewState

    var body: some View {
        HStack(spacing: 10) {
            previewIcon

            VStack(alignment: .leading, spacing: 2) {
                Text(preview.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .lineLimit(1)
                Text(preview.subtitle)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text("Live")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.accentSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(RemoteTheme.key.opacity(0.88))
                )
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.93))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                )
        )
    }

    @ViewBuilder
    private var previewIcon: some View {
        switch preview.content {
        case .disconnected:
            Image(systemName: "tv.slash")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(RemoteTheme.textSecondary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(RemoteTheme.key.opacity(0.9)))
        case let .appIcon(symbol):
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(RemoteTheme.textPrimary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(RemoteTheme.key.opacity(0.92)))
        case let .placeholder(message):
            Image(systemName: "sparkles.tv")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(RemoteTheme.textPrimary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(RemoteTheme.key.opacity(0.92)))
                .accessibilityLabel(message)
        }
    }
}
