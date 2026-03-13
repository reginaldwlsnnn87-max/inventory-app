import Foundation

@MainActor
final class LivePreviewManager {
    func buildPreview(
        nowPlaying: TVNowPlayingState?,
        fallbackShortcut: TVAppShortcut?,
        isConnected: Bool
    ) -> LivePreviewState {
        guard isConnected else {
            return .disconnected
        }

        guard let nowPlaying else {
            return LivePreviewState(
                content: .placeholder(message: "Waiting for playback context"),
                title: "Connected",
                subtitle: "Detecting active app.",
                updatedAt: Date()
            )
        }

        let symbol = fallbackShortcut?.iconSystemName
            ?? iconSymbol(for: nowPlaying)

        let subtitle: String
        if let title = nowPlaying.title, !title.isEmpty {
            subtitle = title
        } else if let detail = nowPlaying.subtitle, !detail.isEmpty {
            subtitle = detail
        } else {
            subtitle = nowPlaying.source.label
        }

        return LivePreviewState(
            content: .appIcon(symbol: symbol),
            title: nowPlaying.appName,
            subtitle: subtitle,
            updatedAt: Date()
        )
    }

    private func iconSymbol(for state: TVNowPlayingState) -> String {
        let token = "\(state.appName) \(state.appID ?? "")".lowercased()
        if token.contains("youtube") {
            return "play.tv.fill"
        }
        if token.contains("netflix") {
            return "film.stack.fill"
        }
        if token.contains("prime") || token.contains("amazon") {
            return "sparkles.tv.fill"
        }
        if token.contains("disney") {
            return "star.circle.fill"
        }
        if token.contains("hulu") {
            return "h.circle.fill"
        }
        if token.contains("apple") {
            return "applelogo.tv"
        }
        return "tv.fill"
    }
}
