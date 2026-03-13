import Foundation

enum TVFeature: Hashable {
    case appAwareControls
    case smartScenes
    case customAutomations
    case talkToTV
    case voiceMacros
    case reliabilityInsights
    case aiCopilot
}

struct TVFeatureGate {
    let preferredMode: TVAppMode
    let premiumSnapshot: TVPremiumSnapshot

    var hasProEntitlement: Bool {
        premiumSnapshot.tier == .pro || premiumSnapshot.isTrialActive
    }

    var effectiveMode: TVAppMode {
        guard preferredMode == .pro else { return .simple }
        return hasProEntitlement ? .pro : .simple
    }

    func isEnabled(_ feature: TVFeature) -> Bool {
        switch feature {
        case .appAwareControls, .smartScenes, .customAutomations, .talkToTV, .voiceMacros, .reliabilityInsights, .aiCopilot:
            return hasProEntitlement
        }
    }
}
