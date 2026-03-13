import Foundation

enum AppProfileID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case primeVideo
    case disneyPlus
    case hulu
    case appleTV
    case youtubeTV

    var id: String { rawValue }

    var displayName: String {
        switch self {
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
        }
    }
}

enum AppProfileSelection: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case auto
    case none
    case primeVideo
    case disneyPlus
    case hulu
    case appleTV
    case youtubeTV

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            return "Auto"
        case .none:
            return "None"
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
        }
    }

    var profileID: AppProfileID? {
        switch self {
        case .auto, .none:
            return nil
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

enum AppMacroTiming: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case slow
    case normal
    case fast

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slow:
            return "Slow"
        case .normal:
            return "Normal"
        case .fast:
            return "Fast"
        }
    }

    var delayMultiplier: Double {
        switch self {
        case .slow:
            return 1.25
        case .normal:
            return 1.0
        case .fast:
            return 0.8
        }
    }
}

struct AppMacroStep: Equatable {
    let command: TVCommand
    let delayMS: UInt64

    init(command: TVCommand, delayMS: UInt64 = 140) {
        self.command = command
        self.delayMS = delayMS
    }
}

struct AppMacro: Identifiable, Equatable {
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
}

struct AppProfile: Identifiable, Equatable {
    let id: AppProfileID
    let displayName: String
    let iconName: String
    let detectionTokens: [String]
    let quickActions: [AppMacro]
}
