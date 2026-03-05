import Foundation

enum AppRootTab: String, CaseIterable, Hashable, Identifiable {
    case remote
    case enhance
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .remote:
            return "Remote"
        case .enhance:
            return "Enhance"
        case .settings:
            return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .remote:
            return "dot.radiowaves.left.and.right"
        case .enhance:
            return "sparkles.tv.fill"
        case .settings:
            return "gearshape.fill"
        }
    }
}

enum AppRoute: Hashable {
    case devices
    case sceneComposer
    case premium(source: String)
}
