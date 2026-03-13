import SwiftUI

struct ContinueWatchingDashboardView: View {
    let items: [ContinueWatchingItem]
    let onResume: (ContinueWatchingItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: RemoteSpacing.xs) {
            Text("Continue Watching")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: RemoteSpacing.xs) {
                    ForEach(items.prefix(6)) { item in
                        Button {
                            Haptics.tap()
                            onResume(item)
                        } label: {
                            VStack(alignment: .leading, spacing: RemoteSpacing.xs - 3) {
                                Text(item.headline)
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(RemoteTheme.textPrimary)
                                    .lineLimit(1)

                                Text(item.detail)
                                    .font(.system(size: 9, weight: .medium, design: .rounded))
                                    .foregroundStyle(RemoteTheme.textTertiary)
                                    .lineLimit(1)

                                if let progress = item.progress {
                                    ProgressView(value: max(0, min(1, progress)))
                                        .tint(RemoteTheme.accentSoft)
                                }
                            }
                            .frame(width: 158, alignment: .leading)
                            .padding(.horizontal, RemoteSpacing.sm - 2)
                            .padding(.vertical, RemoteSpacing.xs + 1)
                            .background(
                                RoundedRectangle(cornerRadius: RemoteRadius.button, style: .continuous)
                                    .fill(RemoteTheme.surfaceMuted)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: RemoteRadius.button, style: .continuous)
                                            .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(RemotePressFeedbackStyle())
                    }
                }
            }
        }
    }
}
