import Foundation

enum DynamicAppFamily: String, CaseIterable, Codable, Hashable {
    case netflix
    case youtube
    case primeVideo
    case disneyPlus
    case hulu
    case appleTV
    case youtubeTV
    case liveTV
    case generic

    var title: String {
        switch self {
        case .netflix:
            return "Netflix"
        case .youtube:
            return "YouTube"
        case .primeVideo:
            return "Prime Video"
        case .disneyPlus:
            return "Disney+"
        case .hulu:
            return "Hulu"
        case .appleTV:
            return "Apple TV"
        case .youtubeTV:
            return "YouTube TV"
        case .liveTV:
            return "Live TV"
        case .generic:
            return "App"
        }
    }
}

struct DynamicAppControlAction: Identifiable, Equatable {
    let id: String
    let title: String
    let iconSystemName: String
    let isAccent: Bool
    let steps: [AppMacroStep]

    init(
        id: String,
        title: String,
        iconSystemName: String,
        isAccent: Bool = false,
        steps: [AppMacroStep]
    ) {
        self.id = id
        self.title = title
        self.iconSystemName = iconSystemName
        self.isAccent = isAccent
        self.steps = steps
    }

    init(macro: AppMacro) {
        id = macro.id
        title = macro.title
        iconSystemName = macro.iconSystemName
        isAccent = macro.isAccent
        steps = macro.steps
    }
}

struct TVAppContextState: Equatable {
    let appName: String
    let appID: String?
    let family: DynamicAppFamily
    let detectedProfileID: AppProfileID?
    let controls: [DynamicAppControlAction]
    let updatedAt: Date

    static let empty = TVAppContextState(
        appName: "No App",
        appID: nil,
        family: .generic,
        detectedProfileID: nil,
        controls: [],
        updatedAt: .distantPast
    )
}

struct ContinueWatchingItem: Identifiable, Codable, Equatable {
    let id: UUID
    let appName: String
    let appID: String?
    let title: String?
    let subtitle: String?
    let progress: Double?
    let capturedAt: Date

    init(
        id: UUID = UUID(),
        appName: String,
        appID: String?,
        title: String?,
        subtitle: String?,
        progress: Double?,
        capturedAt: Date = Date()
    ) {
        self.id = id
        self.appName = appName
        self.appID = appID
        self.title = title
        self.subtitle = subtitle
        self.progress = progress
        self.capturedAt = capturedAt
    }

    var headline: String {
        title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? title ?? appName : appName
    }

    var detail: String {
        var parts: [String] = [appName]
        if let subtitle, !subtitle.isEmpty {
            parts.append(subtitle)
        }
        return parts.joined(separator: " • ")
    }

    var normalizedSignature: String {
        "\(appName.lowercased())|\((title ?? "").lowercased())|\((subtitle ?? "").lowercased())"
    }
}

enum LivePreviewContent: Equatable {
    case disconnected
    case appIcon(symbol: String)
    case placeholder(message: String)
}

struct LivePreviewState: Equatable {
    let content: LivePreviewContent
    let title: String
    let subtitle: String
    let updatedAt: Date

    static let disconnected = LivePreviewState(
        content: .disconnected,
        title: "Not Connected",
        subtitle: "Connect to see active playback context.",
        updatedAt: .distantPast
    )
}

enum DeviceNetworkHealth: String, Equatable {
    case healthy
    case degraded
    case offline
}

struct DeviceStateSnapshot: Equatable {
    let connectionLabel: String
    let isConnected: Bool
    let networkHealth: DeviceNetworkHealth
    let activeAppName: String?
    let activeAppID: String?
    let updatedAt: Date

    static let empty = DeviceStateSnapshot(
        connectionLabel: TVConnectionState.idle.shortLabel,
        isConnected: false,
        networkHealth: .offline,
        activeAppName: nil,
        activeAppID: nil,
        updatedAt: .distantPast
    )
}

struct ConnectionRecoveryStatus: Equatable {
    let attemptCount: Int
    let nextRetryDelay: TimeInterval
    let hint: String?

    static let idle = ConnectionRecoveryStatus(attemptCount: 0, nextRetryDelay: 0, hint: nil)
}
