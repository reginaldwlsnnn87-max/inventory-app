import Foundation

enum QuickActionSemanticID: String, CaseIterable, Equatable, Hashable, Identifiable, Sendable {
    case genericReopenApp
    case genericBack
    case genericHome
    case liveGuide
    case youtubeLike
    case youtubeSubscribe
    case youtubeSpeed
    case youtubeCaptions
    case netflixSkipIntro
    case netflixNextEpisode
    case netflixSubtitles
    case netflixAudio
    case primeSkipRecap
    case primeSubtitles
    case primeNextEpisode
    case disneySkipIntro
    case disneyNextEpisode
    case disneySubtitles
    case huluSkipIntro
    case huluNextEpisode
    case huluSubtitles
    case appleTVPlayPause
    case appleTVSubtitlesAudio
    case youtubeTVGuide
    case youtubeTVLive
    case youtubeTVCaptions

    var id: String { rawValue }
}

enum QuickActionPlacement: Equatable, Sendable {
    case rail
    case panel
}

enum QuickActionVisibilityRule: Equatable, Sendable {
    case hideWhenUnavailable
    case showDisabledWhenUnavailable
}

enum QuickActionAuditState: String, Equatable, Sendable {
    case safe
    case fixed
    case disabled
    case needsFutureWork
}

enum QuickActionUnavailableReason: Equatable, Sendable {
    case notConnected
    case appMismatch(expected: DynamicAppFamily, actual: DynamicAppFamily)
    case requiresReliableFocus
    case unsupportedForCurrentContext
    case unsafePlan(String)
    case executionInProgress

    var userFacingMessage: String {
        switch self {
        case .notConnected:
            return "Connect to your TV first."
        case let .appMismatch(expected, actual):
            return "This action is for \(expected.title), but Pulse sees \(actual.title)."
        case .requiresReliableFocus:
            return "This action isn't reliable without a verified on-screen focus state."
        case .unsupportedForCurrentContext:
            return "Action unavailable right now."
        case let .unsafePlan(message):
            return message
        case .executionInProgress:
            return "Finishing the previous quick action."
        }
    }
}

enum QuickActionFallbackPolicy: Equatable, Sendable {
    case abort
    case retryOnce
}

enum QuickActionPrecondition: Equatable, Sendable {
    case connected
    case expectedFamily(DynamicAppFamily)
    case appIDAvailable
}

enum QuickActionCommandCategory: String, CaseIterable, Equatable, Hashable, Sendable {
    case navigation
    case select
    case back
    case home
    case menu
    case search
    case volume
    case power
    case launchApp
    case input
    case keyboard
    case mute
}

struct QuickActionCommandStep: Equatable, Sendable {
    let command: TVCommand
    let delayMS: UInt64

    init(command: TVCommand, delayMS: UInt64 = 140) {
        self.command = command
        self.delayMS = delayMS
    }
}

struct QuickActionDefinition: Identifiable, Equatable, Sendable {
    let id: String
    let semanticID: QuickActionSemanticID
    let family: DynamicAppFamily
    let title: String
    let iconSystemName: String
    let isAccent: Bool
    let placement: QuickActionPlacement
    let visibilityRule: QuickActionVisibilityRule
    let availability: QuickActionUnavailableReason?
    let auditState: QuickActionAuditState

    init(
        semanticID: QuickActionSemanticID,
        family: DynamicAppFamily,
        title: String,
        iconSystemName: String,
        isAccent: Bool = false,
        placement: QuickActionPlacement,
        visibilityRule: QuickActionVisibilityRule = .hideWhenUnavailable,
        availability: QuickActionUnavailableReason? = nil,
        auditState: QuickActionAuditState
    ) {
        self.id = semanticID.rawValue
        self.semanticID = semanticID
        self.family = family
        self.title = title
        self.iconSystemName = iconSystemName
        self.isAccent = isAccent
        self.placement = placement
        self.visibilityRule = visibilityRule
        self.availability = availability
        self.auditState = auditState
    }

    var isAvailable: Bool {
        availability == nil
    }
}

struct QuickActionContext: Equatable, Sendable {
    let isConnected: Bool
    let nowPlaying: TVNowPlayingState?
    let actualFamily: DynamicAppFamily
    let selectedProfile: AppProfileSelection
}

struct ActionExecutionPlan: Equatable, Sendable {
    let action: QuickActionDefinition
    let strategyName: String
    let preconditions: [QuickActionPrecondition]
    let steps: [QuickActionCommandStep]
    let disallowedCategories: Set<QuickActionCommandCategory>
    let fallbackPolicy: QuickActionFallbackPolicy

    var summary: String {
        guard !steps.isEmpty else { return "No commands" }
        return steps.map { $0.command.rateLimitKey }.joined(separator: " -> ")
    }
}

enum QuickActionResolution: Equatable, Sendable {
    case ready(ActionExecutionPlan)
    case unavailable(QuickActionUnavailableReason, strategyName: String)
}

enum QuickActionExecutionOutcome: Equatable, Sendable {
    case succeeded(latencyMs: Int)
    case unavailable(QuickActionUnavailableReason)
    case rejected(String)
    case failed(stepIndex: Int, reason: String)
}

struct QuickActionDiagnosticEntry: Equatable, Identifiable, Sendable {
    let id: UUID
    let timestamp: Date
    let actionID: String
    let actionTitle: String
    let appFamily: DynamicAppFamily
    let strategyName: String
    let planSummary: String
    let outcome: String
    let details: String?

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        actionID: String,
        actionTitle: String,
        appFamily: DynamicAppFamily,
        strategyName: String,
        planSummary: String,
        outcome: String,
        details: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.actionID = actionID
        self.actionTitle = actionTitle
        self.appFamily = appFamily
        self.strategyName = strategyName
        self.planSummary = planSummary
        self.outcome = outcome
        self.details = details
    }
}

struct QuickActionDiagnosticsSnapshot: Equatable, Sendable {
    let lastActionTitle: String?
    let lastDetectedAppFamily: DynamicAppFamily?
    let lastStrategyName: String?
    let lastPlanSummary: String?
    let lastOutcome: String?
    let lastFailureReason: String?
    let lastUpdatedAt: Date?
    let recentEntries: [QuickActionDiagnosticEntry]

    static let empty = QuickActionDiagnosticsSnapshot(
        lastActionTitle: nil,
        lastDetectedAppFamily: nil,
        lastStrategyName: nil,
        lastPlanSummary: nil,
        lastOutcome: nil,
        lastFailureReason: nil,
        lastUpdatedAt: nil,
        recentEntries: []
    )
}

struct QuickActionAuditRow: Equatable, Identifiable, Sendable {
    let id: String
    let family: DynamicAppFamily
    let title: String
    let auditState: QuickActionAuditState
    let note: String
}

extension TVCommand {
    var quickActionCategory: QuickActionCommandCategory {
        switch self {
        case .up, .down, .left, .right:
            return .navigation
        case .select:
            return .select
        case .back:
            return .back
        case .home:
            return .home
        case .menu:
            return .menu
        case .search:
            return .search
        case .volumeUp, .volumeDown, .setVolume:
            return .volume
        case .mute:
            return .mute
        case .powerOn, .powerOff:
            return .power
        case .launchApp:
            return .launchApp
        case .inputSwitch:
            return .input
        case .keyboardText:
            return .keyboard
        }
    }
}
