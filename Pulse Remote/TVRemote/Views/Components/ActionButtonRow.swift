import SwiftUI

struct ActionButtonRow: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        let systemImage: String
        let tone: RemoteButtonTone
        let isEnabled: Bool
        let action: () -> Void

        init(
            id: String,
            title: String,
            systemImage: String,
            tone: RemoteButtonTone = .secondary,
            isAccent: Bool = false,
            isEnabled: Bool,
            action: @escaping () -> Void
        ) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
            self.tone = isAccent ? .primary : tone
            self.isEnabled = isEnabled
            self.action = action
        }
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: RemoteSpacing.xs) {
            ForEach(items) { item in
                Button {
                    guard item.isEnabled else { return }
                    Haptics.commandOptimistic()
                    item.action()
                } label: {
                    VStack(spacing: RemoteSpacing.xxs) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 15, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: RemoteSizing.controlButtonHeight)
                }
                .buttonStyle(
                    RemoteButtonStyle(
                        tone: item.tone,
                        isActive: false,
                        cornerRadius: RemoteRadius.button
                    )
                )
                .disabled(!item.isEnabled)
                .opacity(item.isEnabled ? 1 : 0.46)
            }
        }
    }
}
