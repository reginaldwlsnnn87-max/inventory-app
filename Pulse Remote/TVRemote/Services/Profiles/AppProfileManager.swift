import Foundation

struct AppProfileManager {
    private let profilesByID: [AppProfileID: AppProfile]

    init(profiles: [AppProfile] = Self.defaultProfiles) {
        profilesByID = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
    }

    var allProfiles: [AppProfile] {
        Self.orderedProfileIDs.compactMap { profilesByID[$0] }
    }

    func profile(for id: AppProfileID) -> AppProfile? {
        profilesByID[id]
    }

    func autoDetectedProfile(nowPlaying: TVNowPlayingState?) -> AppProfile? {
        guard let nowPlaying else { return nil }

        let token = "\(nowPlaying.appName) \(nowPlaying.appID ?? "")".lowercased()
        guard !token.isEmpty else { return nil }

        for profile in allProfiles {
            if profile.detectionTokens.contains(where: { token.contains($0.lowercased()) }) {
                return profile
            }
        }

        return nil
    }

    func resolvedProfile(selection: AppProfileSelection, nowPlaying: TVNowPlayingState?) -> AppProfile? {
        switch selection {
        case .auto:
            return autoDetectedProfile(nowPlaying: nowPlaying)
        case .none:
            return nil
        case .primeVideo:
            return profile(for: .primeVideo)
        case .disneyPlus:
            return profile(for: .disneyPlus)
        case .hulu:
            return profile(for: .hulu)
        case .appleTV:
            return profile(for: .appleTV)
        case .youtubeTV:
            return profile(for: .youtubeTV)
        }
    }
}

private extension AppProfileManager {
    static let orderedProfileIDs: [AppProfileID] = [
        .primeVideo,
        .disneyPlus,
        .hulu,
        .appleTV,
        .youtubeTV
    ]

    static let defaultProfiles: [AppProfile] = [
        AppProfile(
            id: .primeVideo,
            displayName: "Prime Video",
            iconName: "sparkles.tv.fill",
            detectionTokens: ["prime", "amazon", "com.amazon"],
            quickActions: [
                AppMacro(
                    id: "prime.skip_intro",
                    title: "Skip Intro",
                    iconSystemName: "forward.end.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "prime.rewind",
                    title: "Rewind 10s",
                    iconSystemName: "gobackward.10",
                    steps: [
                        AppMacroStep(command: .left)
                    ]
                ),
                AppMacro(
                    id: "prime.forward",
                    title: "Forward 10s",
                    iconSystemName: "goforward.10",
                    steps: [
                        AppMacroStep(command: .right)
                    ]
                ),
                AppMacro(
                    id: "prime.subtitles",
                    title: "Subtitles",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        ),
        AppProfile(
            id: .disneyPlus,
            displayName: "Disney+",
            iconName: "star.circle.fill",
            detectionTokens: ["disney", "disneyplus"],
            quickActions: [
                AppMacro(
                    id: "disney.skip_intro",
                    title: "Skip Intro",
                    iconSystemName: "forward.end.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "disney.next_episode",
                    title: "Next Episode",
                    iconSystemName: "play.rectangle.on.rectangle.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .right, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "disney.rewind",
                    title: "Rewind",
                    iconSystemName: "gobackward.10",
                    steps: [
                        AppMacroStep(command: .left)
                    ]
                ),
                AppMacro(
                    id: "disney.subtitles",
                    title: "Subtitles",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 120),
                        AppMacroStep(command: .up, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        ),
        AppProfile(
            id: .hulu,
            displayName: "Hulu",
            iconName: "h.circle.fill",
            detectionTokens: ["hulu", "com.hulu"],
            quickActions: [
                AppMacro(
                    id: "hulu.skip_intro",
                    title: "Skip Intro",
                    iconSystemName: "forward.end.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "hulu.next_episode",
                    title: "Next Episode",
                    iconSystemName: "play.rectangle.on.rectangle.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "hulu.rewind",
                    title: "Rewind",
                    iconSystemName: "gobackward.10",
                    steps: [
                        AppMacroStep(command: .left)
                    ]
                ),
                AppMacro(
                    id: "hulu.subtitles",
                    title: "Subtitles",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 120),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        ),
        AppProfile(
            id: .appleTV,
            displayName: "Apple TV",
            iconName: "applelogo.tv",
            detectionTokens: ["apple tv", "appletv", "com.apple"],
            quickActions: [
                AppMacro(
                    id: "appletv.play_pause",
                    title: "Play/Pause",
                    iconSystemName: "playpause.fill",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "appletv.rewind",
                    title: "Rewind",
                    iconSystemName: "gobackward.10",
                    steps: [
                        AppMacroStep(command: .left)
                    ]
                ),
                AppMacro(
                    id: "appletv.fast_forward",
                    title: "Fast Forward",
                    iconSystemName: "goforward.10",
                    steps: [
                        AppMacroStep(command: .right)
                    ]
                ),
                AppMacro(
                    id: "appletv.subtitles_audio",
                    title: "Subtitles/Audio",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        ),
        AppProfile(
            id: .youtubeTV,
            displayName: "YouTube TV",
            iconName: "tv.badge.wifi",
            detectionTokens: ["youtube tv", "ytv", "youtube.leanback.ytv.v1"],
            quickActions: [
                AppMacro(
                    id: "ytv.last_channel",
                    title: "Last Channel",
                    iconSystemName: "arrow.uturn.backward",
                    steps: [
                        AppMacroStep(command: .back)
                    ]
                ),
                AppMacro(
                    id: "ytv.guide",
                    title: "Guide",
                    iconSystemName: "list.bullet.rectangle",
                    isAccent: true,
                    steps: [
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "ytv.live",
                    title: "Live",
                    iconSystemName: "dot.radiowaves.left.and.right",
                    steps: [
                        AppMacroStep(command: .up, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                ),
                AppMacro(
                    id: "ytv.captions",
                    title: "Captions",
                    iconSystemName: "captions.bubble.fill",
                    steps: [
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .down, delayMS: 130),
                        AppMacroStep(command: .select)
                    ]
                )
            ]
        )
    ]
}
