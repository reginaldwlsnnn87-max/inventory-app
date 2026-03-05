import Foundation

@MainActor
final class AppContextManager {
    private let profileManager: AppProfileManager

    init(profileManager: AppProfileManager = AppProfileManager()) {
        self.profileManager = profileManager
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
        let resolvedProfile = profileManager.resolvedProfile(selection: selectedProfile, nowPlaying: nowPlaying)

        let controls = buildControls(
            family: family,
            nowPlaying: nowPlaying,
            resolvedProfile: resolvedProfile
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

    private func detectFamily(from state: TVNowPlayingState) -> DynamicAppFamily {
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

    private func buildControls(
        family: DynamicAppFamily,
        nowPlaying: TVNowPlayingState,
        resolvedProfile: AppProfile?
    ) -> [DynamicAppControlAction] {
        if let resolvedProfile {
            return resolvedProfile.quickActions.prefix(4).map(DynamicAppControlAction.init)
        }

        switch family {
        case .netflix:
            return [
                DynamicAppControlAction(
                    id: "netflix.skip_intro",
                    title: "Skip Intro",
                    iconSystemName: "forward.end.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "netflix.next_episode",
                    title: "Next Episode",
                    iconSystemName: "play.rectangle.on.rectangle.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .right, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "netflix.subtitles",
                    title: "Subtitles",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "netflix.audio",
                    title: "Audio",
                    iconSystemName: "speaker.wave.2.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 120),
                        AppMacroStep(command: .right, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        case .youtube:
            return [
                DynamicAppControlAction(
                    id: "youtube.like",
                    title: "Like",
                    iconSystemName: "hand.thumbsup.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 110),
                        AppMacroStep(command: .right, delayMS: 110),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "youtube.subscribe",
                    title: "Subscribe",
                    iconSystemName: "bell.badge.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 110),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "youtube.speed",
                    title: "Speed",
                    iconSystemName: "speedometer",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 110),
                        AppMacroStep(command: .left, delayMS: 110),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "youtube.captions",
                    title: "Captions",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 110),
                        AppMacroStep(command: .up, delayMS: 110),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        case .primeVideo:
            return [
                DynamicAppControlAction(
                    id: "prime.skip_recap",
                    title: "Skip Recap",
                    iconSystemName: "forward.end.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "prime.subtitles",
                    title: "Subtitles",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                DynamicAppControlAction(
                    id: "prime.next_episode",
                    title: "Next Episode",
                    iconSystemName: "play.rectangle.on.rectangle.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .right, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        case .liveTV:
            return [
                DynamicAppControlAction(
                    id: "live.guide",
                    title: "Guide",
                    iconSystemName: "list.bullet.rectangle",
                    isAccent: true,
                    steps: [AppMacroStep(command: .menu)]
                ),
                DynamicAppControlAction(
                    id: "live.back",
                    title: "Back",
                    iconSystemName: "arrow.left",
                    steps: [AppMacroStep(command: .back)]
                ),
                DynamicAppControlAction(
                    id: "live.home",
                    title: "Home",
                    iconSystemName: "house.fill",
                    steps: [AppMacroStep(command: .home)]
                )
            ]
        case .disneyPlus, .hulu, .appleTV, .youtubeTV, .generic:
            if let appID = nowPlaying.appID?.trimmingCharacters(in: .whitespacesAndNewlines), !appID.isEmpty {
                return [
                    DynamicAppControlAction(
                        id: "generic.reopen",
                        title: "Reopen App",
                        iconSystemName: "arrow.clockwise.circle.fill",
                        steps: [AppMacroStep(command: .launchApp(appID))]
                    ),
                    DynamicAppControlAction(
                        id: "generic.back",
                        title: "Back",
                        iconSystemName: "arrow.left",
                        steps: [AppMacroStep(command: .back)]
                    ),
                    DynamicAppControlAction(
                        id: "generic.home",
                        title: "Home",
                        iconSystemName: "house.fill",
                        steps: [AppMacroStep(command: .home)]
                    )
                ]
            }

            return [
                DynamicAppControlAction(
                    id: "generic.back",
                    title: "Back",
                    iconSystemName: "arrow.left",
                    steps: [AppMacroStep(command: .back)]
                ),
                DynamicAppControlAction(
                    id: "generic.home",
                    title: "Home",
                    iconSystemName: "house.fill",
                    steps: [AppMacroStep(command: .home)]
                )
            ]
        }
    }
}
