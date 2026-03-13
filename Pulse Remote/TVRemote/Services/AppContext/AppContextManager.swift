import Foundation

@MainActor
final class AppContextManager {
    private let profileManager: AppProfileManager
    private let quickActionResolver: AppQuickActionResolver

    convenience init() {
        let profileManager = AppProfileManager()
        self.init(profileManager: profileManager, quickActionResolver: AppQuickActionResolver(profileManager: profileManager))
    }

    init(
        profileManager: AppProfileManager,
        quickActionResolver: AppQuickActionResolver? = nil
    ) {
        self.profileManager = profileManager
        self.quickActionResolver = quickActionResolver ?? AppQuickActionResolver(profileManager: profileManager)
    }

    func resolveContext(
        nowPlaying: TVNowPlayingState?,
        selectedProfile: AppProfileSelection
    ) -> TVAppContextState {
        guard let nowPlaying else {
            return .empty
        }

        let family = detectFamily(from: nowPlaying)
        let detectedProfile = profileManager.autoDetectedProfile(nowPlaying: nowPlaying)
        let controls = quickActionResolver.railActions(
            context: QuickActionContext(
                isConnected: true,
                nowPlaying: nowPlaying,
                actualFamily: family,
                selectedProfile: selectedProfile
            )
        )

        return TVAppContextState(
            appName: nowPlaying.appName,
            appID: nowPlaying.appID,
            family: family,
            detectedProfileID: detectedProfile?.id,
            controls: controls,
            updatedAt: Date()
        )
    }

    func detectFamily(from state: TVNowPlayingState) -> DynamicAppFamily {
        if state.source == .liveTV {
            return .liveTV
        }

        let token = "\(state.appName) \(state.appID ?? "")".lowercased()

        if token.contains("youtube tv") || token.contains("ytv") || token.contains("youtube.leanback.ytv") {
            return .youtubeTV
        }
        if token.contains("youtube") {
            return .youtube
        }
        if token.contains("netflix") {
            return .netflix
        }
        if token.contains("prime") || token.contains("amazon") {
            return .primeVideo
        }
        if token.contains("disney") {
            return .disneyPlus
        }
        if token.contains("hulu") {
            return .hulu
        }
        if token.contains("apple tv") || token.contains("appletv") || token.contains("com.apple") {
            return .appleTV
        }
        return .generic
    }
}
