import Foundation

enum TVAppMode: String, CaseIterable, Codable, Identifiable {
    case simple
    case pro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .simple:
            return "Simple"
        case .pro:
            return "Pro"
        }
    }

    var subtitle: String {
        switch self {
        case .simple:
            return "Fast essentials with low visual noise."
        case .pro:
            return "Advanced controls, automation, and insights."
        }
    }
}
