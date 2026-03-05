import SwiftUI

struct ContinueWatchingDashboardView: View {
    let items: [ContinueWatchingItem]
    let onResume: (ContinueWatchingItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Continue Watching", systemImage: "play.tv.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Spacer(minLength: 8)
                Text("Recent")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items.prefix(6)) { item in
                        Button {
                            Haptics.tap()
                            onResume(item)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.headline)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(RemoteTheme.textPrimary)
                                    .lineLimit(1)
                                Text(item.detail)
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(RemoteTheme.textSecondary)
                                    .lineLimit(1)
                                if let progress = item.progress {
                                    ProgressView(value: max(0, min(1, progress)))
                                        .tint(RemoteTheme.accentSoft)
                                }
                            }
                            .frame(width: 176, alignment: .leading)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(RemoteTheme.key.opacity(0.95))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                )
        )
    }
}
