import Foundation

protocol AppQuickActionStrategy {
    var family: DynamicAppFamily { get }
    var name: String { get }

    func railActions(context: QuickActionContext) -> [QuickActionDefinition]
    func panelActions(context: QuickActionContext) -> [QuickActionDefinition]
    func resolveExecution(
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution
}

@MainActor
final class AppQuickActionResolver {
    convenience init() {
        self.init(profileManager: AppProfileManager())
    }

    init(profileManager: AppProfileManager) {
        _ = profileManager
    }

    func railActions(context: QuickActionContext) -> [QuickActionDefinition] {
        let strategy = strategy(for: context)
        let available = strategy.railActions(context: context).filter(\.isAvailable)
        return Array(available.prefix(3))
    }

    func panelActions(context: QuickActionContext) -> [QuickActionDefinition] {
        let strategy = strategy(for: context)
        return Array(strategy.panelActions(context: context).prefix(4))
    }

    func resolveExecution(
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution {
        let resolution = strategy(for: context, explicitFamily: action.family).resolveExecution(for: action, context: context)
        return validate(resolution: resolution, for: action, context: context)
    }

    func auditRows(context: QuickActionContext) -> [QuickActionAuditRow] {
        panelActions(context: context).map { action in
            let note = action.availability?.userFacingMessage ?? "Deterministic plan"
            return QuickActionAuditRow(
                id: action.id,
                family: action.family,
                title: action.title,
                auditState: action.auditState,
                note: note
            )
        }
    }

    private func strategy(for context: QuickActionContext, explicitFamily: DynamicAppFamily? = nil) -> any AppQuickActionStrategy {
        let family = explicitFamily ?? resolvedFamily(for: context)
        switch family {
        case .generic:
            return GenericAppQuickActionStrategy()
        case .liveTV:
            return LiveTVQuickActionStrategy()
        case .youtube:
            return DisabledFocusActionStrategy(
                family: .youtube,
                strategyName: "YouTubeQuickActionStrategy",
                disabledActions: [
                    (.youtubeLike, "Like", "hand.thumbsup.fill"),
                    (.youtubeSubscribe, "Subscribe", "bell.badge.fill"),
                    (.youtubeSpeed, "Speed", "speedometer"),
                    (.youtubeCaptions, "Captions", "captions.bubble.fill")
                ]
            )
        case .netflix:
            return DisabledFocusActionStrategy(
                family: .netflix,
                strategyName: "NetflixQuickActionStrategy",
                disabledActions: [
                    (.netflixSkipIntro, "Skip Intro", "forward.end.fill"),
                    (.netflixNextEpisode, "Next Episode", "play.rectangle.on.rectangle.fill"),
                    (.netflixSubtitles, "Subtitles", "captions.bubble.fill"),
                    (.netflixAudio, "Audio", "speaker.wave.2.fill")
                ]
            )
        case .primeVideo:
            return DisabledFocusActionStrategy(
                family: .primeVideo,
                strategyName: "PrimeVideoQuickActionStrategy",
                disabledActions: [
                    (.primeSkipRecap, "Skip Recap", "forward.end.fill"),
                    (.primeSubtitles, "Subtitles", "captions.bubble.fill"),
                    (.primeNextEpisode, "Next Episode", "play.rectangle.on.rectangle.fill")
                ]
            )
        case .disneyPlus:
            return DisabledFocusActionStrategy(
                family: .disneyPlus,
                strategyName: "DisneyPlusQuickActionStrategy",
                disabledActions: [
                    (.disneySkipIntro, "Skip Intro", "forward.end.fill"),
                    (.disneyNextEpisode, "Next Episode", "play.rectangle.on.rectangle.fill"),
                    (.disneySubtitles, "Subtitles", "captions.bubble.fill")
                ]
            )
        case .hulu:
            return DisabledFocusActionStrategy(
                family: .hulu,
                strategyName: "HuluQuickActionStrategy",
                disabledActions: [
                    (.huluSkipIntro, "Skip Intro", "forward.end.fill"),
                    (.huluNextEpisode, "Next Episode", "play.rectangle.on.rectangle.fill"),
                    (.huluSubtitles, "Subtitles", "captions.bubble.fill")
                ]
            )
        case .appleTV:
            return DisabledFocusActionStrategy(
                family: .appleTV,
                strategyName: "AppleTVQuickActionStrategy",
                disabledActions: [
                    (.appleTVPlayPause, "Play/Pause", "playpause.fill"),
                    (.appleTVSubtitlesAudio, "Subtitles/Audio", "captions.bubble.fill")
                ]
            )
        case .youtubeTV:
            return DisabledFocusActionStrategy(
                family: .youtubeTV,
                strategyName: "YouTubeTVQuickActionStrategy",
                disabledActions: [
                    (.youtubeTVGuide, "Guide", "list.bullet.rectangle"),
                    (.youtubeTVLive, "Live", "dot.radiowaves.left.and.right"),
                    (.youtubeTVCaptions, "Captions", "captions.bubble.fill")
                ]
            )
        }
    }

    private func validate(
        resolution: QuickActionResolution,
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution {
        guard case let .ready(plan) = resolution else { return resolution }

        for precondition in plan.preconditions {
            switch precondition {
            case .connected:
                guard context.isConnected else {
                    return .unavailable(.notConnected, strategyName: plan.strategyName)
                }
            case let .expectedFamily(expected):
                let actual = resolvedFamily(for: context)
                guard actual == expected else {
                    return .unavailable(.appMismatch(expected: expected, actual: actual), strategyName: plan.strategyName)
                }
            case .appIDAvailable:
                let appID = context.nowPlaying?.appID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !appID.isEmpty else {
                    return .unavailable(.unsupportedForCurrentContext, strategyName: plan.strategyName)
                }
            }
        }

        let unsafeCommands = plan.steps.filter { plan.disallowedCategories.contains($0.command.quickActionCategory) }
        if let unsafeStep = unsafeCommands.first {
            return .unavailable(
                .unsafePlan("Unsafe command blocked: \(unsafeStep.command.rateLimitKey)"),
                strategyName: plan.strategyName
            )
        }

        guard !plan.steps.isEmpty else {
            return .unavailable(.unsafePlan("Execution plan is empty."), strategyName: plan.strategyName)
        }

        if action.availability != nil {
            return .unavailable(action.availability ?? .unsupportedForCurrentContext, strategyName: plan.strategyName)
        }

        return .ready(plan)
    }

    private func resolvedFamily(for context: QuickActionContext) -> DynamicAppFamily {
        switch context.selectedProfile {
        case .auto:
            return context.actualFamily
        case .none:
            return .generic
        case .primeVideo:
            return .primeVideo
        case .disneyPlus:
            return .disneyPlus
        case .hulu:
            return .hulu
        case .appleTV:
            return .appleTV
        case .youtubeTV:
            return .youtubeTV
        }
    }
}

private struct GenericAppQuickActionStrategy: AppQuickActionStrategy {
    let family: DynamicAppFamily = .generic
    let name = "GenericAppQuickActionStrategy"

    func railActions(context: QuickActionContext) -> [QuickActionDefinition] {
        []
    }

    func panelActions(context: QuickActionContext) -> [QuickActionDefinition] {
        genericActions(for: context, includeBack: true)
            .filter { $0.placement == .panel }
    }

    func resolveExecution(
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution {
        guard let availability = action.availability else {
            switch action.semanticID {
            case .genericReopenApp:
                guard let appID = context.nowPlaying?.appID?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !appID.isEmpty else {
                    return .unavailable(.unsupportedForCurrentContext, strategyName: name)
                }

                return .ready(
                    ActionExecutionPlan(
                        action: action,
                        strategyName: name,
                        preconditions: [.connected, .appIDAvailable],
                        steps: [QuickActionCommandStep(command: .launchApp(appID))],
                        disallowedCategories: [.power, .volume, .mute, .keyboard],
                        fallbackPolicy: .abort
                    )
                )

            case .genericBack:
                return .ready(
                    ActionExecutionPlan(
                        action: action,
                        strategyName: name,
                        preconditions: [.connected],
                        steps: [QuickActionCommandStep(command: .back)],
                        disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
                        fallbackPolicy: .abort
                    )
                )

            case .genericHome:
                return .ready(
                    ActionExecutionPlan(
                        action: action,
                        strategyName: name,
                        preconditions: [.connected],
                        steps: [QuickActionCommandStep(command: .home)],
                        disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
                        fallbackPolicy: .abort
                    )
                )

            default:
                return .unavailable(.unsupportedForCurrentContext, strategyName: name)
            }
        }

        return .unavailable(availability, strategyName: name)
    }

    fileprivate func genericActions(for context: QuickActionContext, includeBack: Bool) -> [QuickActionDefinition] {
        var actions: [QuickActionDefinition] = []
        let baseAvailability = context.isConnected ? nil : QuickActionUnavailableReason.notConnected
        let hasAppID = context.nowPlaying?.appID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false

        actions.append(
            QuickActionDefinition(
                semanticID: .genericReopenApp,
                family: context.actualFamily,
                title: "Reopen App",
                iconSystemName: "arrow.clockwise.circle.fill",
                isAccent: true,
                placement: .rail,
                availability: baseAvailability ?? (hasAppID ? nil : .unsupportedForCurrentContext),
                auditState: .safe
            )
        )

        if includeBack {
            actions.append(
                QuickActionDefinition(
                    semanticID: .genericBack,
                    family: context.actualFamily,
                    title: "Back",
                    iconSystemName: "arrow.left",
                    placement: .rail,
                    availability: baseAvailability,
                    auditState: .safe
                )
            )
        }

        actions.append(
            QuickActionDefinition(
                semanticID: .genericHome,
                family: context.actualFamily,
                title: "Home",
                iconSystemName: "house.fill",
                placement: .panel,
                availability: baseAvailability,
                auditState: .safe
            )
        )

        return actions
    }
}

private struct LiveTVQuickActionStrategy: AppQuickActionStrategy {
    let family: DynamicAppFamily = .liveTV
    let name = "LiveTVQuickActionStrategy"

    func railActions(context: QuickActionContext) -> [QuickActionDefinition] {
        allActions(context: context).filter { $0.placement == .rail }
    }

    func panelActions(context: QuickActionContext) -> [QuickActionDefinition] {
        allActions(context: context)
    }

    func resolveExecution(
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution {
        guard let availability = action.availability else {
            let plan: ActionExecutionPlan
            switch action.semanticID {
            case .liveGuide:
                plan = ActionExecutionPlan(
                    action: action,
                    strategyName: name,
                    preconditions: [.connected, .expectedFamily(.liveTV)],
                    steps: [QuickActionCommandStep(command: .menu)],
                    disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
                    fallbackPolicy: .abort
                )
            case .genericBack:
                plan = ActionExecutionPlan(
                    action: action,
                    strategyName: name,
                    preconditions: [.connected, .expectedFamily(.liveTV)],
                    steps: [QuickActionCommandStep(command: .back)],
                    disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
                    fallbackPolicy: .abort
                )
            case .genericHome:
                plan = ActionExecutionPlan(
                    action: action,
                    strategyName: name,
                    preconditions: [.connected],
                    steps: [QuickActionCommandStep(command: .home)],
                    disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
                    fallbackPolicy: .abort
                )
            default:
                return .unavailable(.unsupportedForCurrentContext, strategyName: name)
            }
            return .ready(plan)
        }

        return .unavailable(availability, strategyName: name)
    }

    private func allActions(context: QuickActionContext) -> [QuickActionDefinition] {
        let availability = context.isConnected ? nil : QuickActionUnavailableReason.notConnected
        return [
            QuickActionDefinition(
                semanticID: .liveGuide,
                family: .liveTV,
                title: "Guide",
                iconSystemName: "list.bullet.rectangle",
                isAccent: true,
                placement: .rail,
                availability: availability,
                auditState: .fixed
            ),
            QuickActionDefinition(
                semanticID: .genericBack,
                family: .liveTV,
                title: "Back",
                iconSystemName: "arrow.left",
                placement: .rail,
                availability: availability,
                auditState: .safe
            ),
            QuickActionDefinition(
                semanticID: .genericHome,
                family: .liveTV,
                title: "Home",
                iconSystemName: "house.fill",
                placement: .panel,
                availability: availability,
                auditState: .safe
            )
        ]
    }
}

private struct DisabledFocusActionStrategy: AppQuickActionStrategy {
    let family: DynamicAppFamily
    let name: String
    let disabledActions: [(QuickActionSemanticID, String, String)]

    init(
        family: DynamicAppFamily,
        strategyName: String,
        disabledActions: [(QuickActionSemanticID, String, String)]
    ) {
        self.family = family
        self.name = strategyName
        self.disabledActions = disabledActions
    }

    func railActions(context: QuickActionContext) -> [QuickActionDefinition] {
        []
    }

    func panelActions(context: QuickActionContext) -> [QuickActionDefinition] {
        var actions = disabledFocusActions(context: context)
        let generic = GenericAppQuickActionStrategy()
            .genericActions(for: adjustedContext(context), includeBack: false)
            .filter { $0.semanticID == .genericReopenApp || $0.semanticID == .genericHome }
        actions.append(contentsOf: generic)
        return actions
    }

    func resolveExecution(
        for action: QuickActionDefinition,
        context: QuickActionContext
    ) -> QuickActionResolution {
        if let availability = action.availability {
            return .unavailable(availability, strategyName: name)
        }

        return GenericAppQuickActionStrategy().resolveExecution(for: action, context: adjustedContext(context))
    }

    private func adjustedContext(_ context: QuickActionContext) -> QuickActionContext {
        QuickActionContext(
            isConnected: context.isConnected,
            nowPlaying: context.nowPlaying,
            actualFamily: family,
            selectedProfile: context.selectedProfile
        )
    }

    private func disabledFocusActions(context: QuickActionContext) -> [QuickActionDefinition] {
        let mismatchReason: QuickActionUnavailableReason? = {
            let actual = context.actualFamily
            guard actual != .generic, actual != family else { return nil }
            return .appMismatch(expected: family, actual: actual)
        }()

        let unavailableReason = mismatchReason
            ?? (context.isConnected ? .requiresReliableFocus : .notConnected)

        return disabledActions.map { semanticID, title, icon in
            QuickActionDefinition(
                semanticID: semanticID,
                family: family,
                title: title,
                iconSystemName: icon,
                placement: .panel,
                visibilityRule: .showDisabledWhenUnavailable,
                availability: unavailableReason,
                auditState: mismatchReason == nil ? .disabled : .needsFutureWork
            )
        }
    }
}
