import Foundation

enum TVWakeMethod: String, Codable, Equatable, Sendable {
    case combinedBurst
    case lastKnownBroadcast
    case directedBroadcast
    case globalBroadcast
}

enum TVWakeCapabilityState: String, Codable, Equatable, Sendable {
    case unknown
    case likelySupported
    case verifiedSupported
    case unreliable
    case setupRequired
}

enum TVWakeFailureCategory: String, Codable, Equatable, Sendable {
    case missingMAC
    case invalidMAC
    case packetSendFailed
    case noWakeSignal
    case sessionRestoreFailed
    case alreadyAwake
    case localNetworkUnavailable
    case unknown
}

enum TVWakeSuggestedAction: Equatable, Sendable {
    case retry
    case reconnect
    case openWakeSetup
}

enum TVWakeUserFacingReason: Equatable, Sendable {
    case setupNeeded
    case networkIssue
    case tvNotReachable
    case unsupportedConfiguration
    case unknown
}

enum TVWakeUIPhase: Equatable, Sendable {
    case preparing
    case sending
    case checking
    case reconnecting
}

enum TVWakeUIStatus: Equatable, Sendable {
    case idle
    case inProgress(phase: TVWakeUIPhase, startedAt: Date)
    case success(message: String)
    case uncertain(message: String, suggestedAction: TVWakeSuggestedAction?)
    case failure(reason: TVWakeUserFacingReason, suggestedAction: TVWakeSuggestedAction?)

    var isInProgress: Bool {
        if case .inProgress = self {
            return true
        }
        return false
    }

    var message: String? {
        switch self {
        case .idle:
            return nil
        case let .inProgress(phase, _):
            switch phase {
            case .preparing:
                return "Preparing TV wake…"
            case .sending:
                return "Turning on TV…"
            case .checking:
                return "Checking TV…"
            case .reconnecting:
                return "Connecting…"
            }
        case let .success(message):
            return message
        case let .uncertain(message, _):
            return message
        case let .failure(reason, _):
            switch reason {
            case .setupNeeded:
                return "Wake setup needs attention."
            case .networkIssue:
                return "The network may be blocking TV wake."
            case .tvNotReachable:
                return "We couldn’t confirm the TV woke up."
            case .unsupportedConfiguration:
                return "This TV may not stay wake-ready while off."
            case .unknown:
                return "Couldn’t wake TV."
            }
        }
    }
}

enum TVWakeState: Equatable, Sendable {
    case idle
    case preparing
    case sendingWake
    case awaitingNetwork
    case probing
    case reconnecting
    case success
    case uncertain(TVWakeFailureCategory?)
    case failure(TVWakeFailureCategory)
    case cooldown

    var isTerminal: Bool {
        switch self {
        case .success, .failure, .cooldown:
            return true
        default:
            return false
        }
    }
}

enum TVWakeEvent: Equatable, Sendable {
    case startPreparing
    case startSendingWake
    case finishSendingWake
    case startProbing
    case startReconnecting
    case reconnectSucceeded
    case becomeUncertain(TVWakeFailureCategory?)
    case fail(TVWakeFailureCategory)
    case enterCooldown
    case reset
}

struct TVWakeEndpoint: Hashable, Sendable {
    let host: String
    let port: UInt16
}

struct TVWakeRetryPolicy: Equatable, Sendable {
    let sendMomentsMs: [Int]
    let verificationMomentsMs: [Int]
    let rediscoveryMomentsMs: [Int]
    let ports: [UInt16]
    let refresherWakeIndex: Int?
    let successCooldownMs: Int
    let failureCooldownMs: Int

    init(
        sendMomentsMs: [Int],
        verificationMomentsMs: [Int],
        rediscoveryMomentsMs: [Int] = [],
        ports: [UInt16],
        refresherWakeIndex: Int?,
        successCooldownMs: Int,
        failureCooldownMs: Int
    ) {
        self.sendMomentsMs = sendMomentsMs
        self.verificationMomentsMs = verificationMomentsMs
        self.rediscoveryMomentsMs = rediscoveryMomentsMs
        self.ports = ports
        self.refresherWakeIndex = refresherWakeIndex
        self.successCooldownMs = successCooldownMs
        self.failureCooldownMs = failureCooldownMs
    }

    static let `default` = TVWakeRetryPolicy(
        sendMomentsMs: [0, 180, 450, 1200, 1800],
        verificationMomentsMs: [900, 1500, 2200, 3200, 4500, 6500, 9000],
        rediscoveryMomentsMs: [3200, 6500],
        ports: [9, 7],
        refresherWakeIndex: 2,
        successCooldownMs: 1500,
        failureCooldownMs: 2500
    )
}

struct TVWakeProfile: Codable, Equatable, Sendable {
    let deviceID: String
    var displayName: String
    var macAddress: String?
    var lastKnownIP: String?
    var lastKnownBroadcastAddress: String?
    var lastKnownSubnetMask: String?
    var lastSeenAt: Date?
    var lastWakeAttemptAt: Date?
    var lastWakeSucceededAt: Date?
    var lastReconnectLatencyMs: Int?
    var lastSuccessfulWakeMethod: TVWakeMethod?
    var preferredWakeStrategy: TVWakeMethod?
    var wakeCapability: TVWakeCapabilityState
    var wakeConfidenceScore: Double
    var consecutiveWakeFailures: Int
    var lastFailureCategory: TVWakeFailureCategory?
    var requiresWakeSetup: Bool

    init(
        deviceID: String,
        displayName: String,
        macAddress: String? = nil,
        lastKnownIP: String? = nil,
        lastKnownBroadcastAddress: String? = nil,
        lastKnownSubnetMask: String? = nil,
        lastSeenAt: Date? = nil,
        lastWakeAttemptAt: Date? = nil,
        lastWakeSucceededAt: Date? = nil,
        lastReconnectLatencyMs: Int? = nil,
        lastSuccessfulWakeMethod: TVWakeMethod? = nil,
        preferredWakeStrategy: TVWakeMethod? = nil,
        wakeCapability: TVWakeCapabilityState = .unknown,
        wakeConfidenceScore: Double = 0.5,
        consecutiveWakeFailures: Int = 0,
        lastFailureCategory: TVWakeFailureCategory? = nil,
        requiresWakeSetup: Bool = false
    ) {
        self.deviceID = deviceID
        self.displayName = displayName
        self.macAddress = macAddress
        self.lastKnownIP = lastKnownIP
        self.lastKnownBroadcastAddress = lastKnownBroadcastAddress
        self.lastKnownSubnetMask = lastKnownSubnetMask
        self.lastSeenAt = lastSeenAt
        self.lastWakeAttemptAt = lastWakeAttemptAt
        self.lastWakeSucceededAt = lastWakeSucceededAt
        self.lastReconnectLatencyMs = lastReconnectLatencyMs
        self.lastSuccessfulWakeMethod = lastSuccessfulWakeMethod
        self.preferredWakeStrategy = preferredWakeStrategy
        self.wakeCapability = wakeCapability
        self.wakeConfidenceScore = wakeConfidenceScore
        self.consecutiveWakeFailures = consecutiveWakeFailures
        self.lastFailureCategory = lastFailureCategory
        self.requiresWakeSetup = requiresWakeSetup
    }

    static func from(device: TVDevice, network: TVLocalIPv4NetworkInfo? = nil) -> TVWakeProfile {
        TVWakeProfile(
            deviceID: device.id,
            displayName: device.name,
            macAddress: device.wakeMACAddress,
            lastKnownIP: device.ip,
            lastKnownBroadcastAddress: network?.broadcastAddress,
            lastKnownSubnetMask: network?.subnetMask,
            lastSeenAt: device.lastConnectedAt,
            preferredWakeStrategy: .combinedBurst,
            wakeCapability: device.wakeMACAddress == nil ? .setupRequired : .likelySupported,
            wakeConfidenceScore: device.wakeMACAddress == nil ? 0.15 : 0.55,
            requiresWakeSetup: device.wakeMACAddress == nil
        )
    }
}

struct TVWakeAttemptContext: Equatable, Sendable {
    let attemptID: UUID
    let deviceID: String
    let startedAt: Date
    var profile: TVWakeProfile
    var state: TVWakeState
    var endpoints: [TVWakeEndpoint]
}

enum TVWakeVerificationOutcome: Equatable, Sendable {
    case connected(latencyMs: Int)
    case uncertain(TVWakeFailureCategory?)
    case cancelled
}

struct TVWakeDiagnosticEntry: Equatable, Sendable {
    let attemptID: UUID
    let deviceID: String
    let timestamp: Date
    let event: String
    let metadata: [String: String]
}

struct TVLocalIPv4NetworkInfo: Equatable, Sendable {
    let address: String
    let subnetMask: String
    let broadcastAddress: String
}
