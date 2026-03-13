import SwiftUI

struct RemoteContextRailView: View {
    struct Action: Identifiable {
        let id: String
        let title: String
        let systemImage: String
        let tone: RemoteButtonTone
        let isEnabled: Bool
        let action: () -> Void
    }

    let title: String
    let badgeText: String?
    let icon: AnyView?
    let isCompactLayout: Bool
    let isRegularLayout: Bool
    let actions: [Action]

    var body: some View {
        VStack(alignment: .leading, spacing: isCompactLayout ? 6 : RemoteSpacing.xs) {
            HStack(spacing: 10) {
                if let icon {
                    icon
                }

                Text(title)
                    .font(.system(size: isRegularLayout ? 13 : (isCompactLayout ? 11 : 12), weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let badgeText, !badgeText.isEmpty {
                    Text(badgeText)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(RemoteTheme.surfaceMuted.opacity(0.62))
                        )
                }
            }

            if !actions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: RemoteSpacing.xs) {
                        ForEach(Array(actions.prefix(4).enumerated()), id: \.element.id) { index, action in
                            contextActionCard(action, isFeatured: index == 0)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .contentMargins(.horizontal, 0, for: .scrollContent)
            }
        }
        .padding(.top, isCompactLayout ? 2 : 0)
    }

    private func contextActionCard(_ action: Action, isFeatured: Bool) -> some View {
        let featuredWidth: CGFloat = isRegularLayout ? 152 : (isCompactLayout ? 120 : 132)
        let secondaryWidth: CGFloat = isRegularLayout ? 124 : (isCompactLayout ? 104 : 112)
        let featuredHeight: CGFloat = isRegularLayout ? 92 : (isCompactLayout ? 82 : 88)
        let secondaryHeight: CGFloat = isRegularLayout ? 80 : (isCompactLayout ? 72 : 76)

        return Button {
            Haptics.commandOptimistic()
            action.action()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: action.systemImage)
                    .font(.system(size: isFeatured ? (isRegularLayout ? 18 : 17) : (isCompactLayout ? 14 : 15), weight: .semibold))
                    .foregroundStyle(isFeatured ? RemoteTheme.textPrimary : RemoteTheme.textSecondary)

                Text(action.title)
                    .font(.system(size: isFeatured ? (isCompactLayout ? 11 : 12) : (isCompactLayout ? 10 : 11), weight: .semibold, design: .rounded))
                    .foregroundStyle(isFeatured ? RemoteTheme.textPrimary : RemoteTheme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                Spacer(minLength: 0)
            }
            .frame(width: isFeatured ? featuredWidth : secondaryWidth, height: isFeatured ? featuredHeight : secondaryHeight, alignment: .leading)
            .padding(.horizontal, isCompactLayout ? 11 : 12)
            .padding(.vertical, isCompactLayout ? 9 : 10)
        }
        .buttonStyle(
            RemoteButtonStyle(
                tone: action.tone,
                cornerRadius: isCompactLayout ? 16 : 18,
                fillsWidth: false
            )
        )
        .disabled(!action.isEnabled)
        .opacity(action.isEnabled ? 1 : 0.38)
    }
}
