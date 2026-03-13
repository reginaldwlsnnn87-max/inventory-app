import Foundation

@MainActor
final class DeviceWakeStore {
    private let storage: TVKeyValueStore
    private let storageKey: String

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = "tvremote.wake_profiles.v1"
    ) {
        self.storage = defaults
        self.storageKey = storageKey
    }

    init(
        storage: TVKeyValueStore,
        storageKey: String = "tvremote.wake_profiles.v1"
    ) {
        self.storage = storage
        self.storageKey = storageKey
    }

    func profile(for deviceID: String) -> TVWakeProfile? {
        loadProfiles()[deviceID]
    }

    func upsert(from device: TVDevice, network: TVLocalIPv4NetworkInfo?) {
        var profiles = loadProfiles()
        var profile = profiles[device.id] ?? TVWakeProfile.from(device: device, network: network)
        profile.displayName = device.name
        profile.lastKnownIP = device.ip
        if let wakeMACAddress = device.wakeMACAddress {
            profile.macAddress = wakeMACAddress
            profile.requiresWakeSetup = false
            if profile.wakeCapability == .setupRequired {
                profile.wakeCapability = .likelySupported
            }
        }
        if let lastConnectedAt = device.lastConnectedAt {
            profile.lastSeenAt = lastConnectedAt
        }
        if let network {
            profile.lastKnownBroadcastAddress = network.broadcastAddress
            profile.lastKnownSubnetMask = network.subnetMask
        }
        profiles[device.id] = profile
        saveProfiles(profiles)
    }

    func updateWakeMACAddress(_ macAddress: String?, for deviceID: String, displayName: String? = nil) {
        var profiles = loadProfiles()
        var profile = profiles[deviceID] ?? TVWakeProfile(deviceID: deviceID, displayName: displayName ?? "LG TV")
        profile.displayName = displayName ?? profile.displayName
        profile.macAddress = macAddress
        profile.requiresWakeSetup = macAddress == nil
        profile.wakeCapability = macAddress == nil
            ? .setupRequired
            : TVWakeCapabilityState.max(profile.wakeCapability, .likelySupported)
        profile.wakeConfidenceScore = macAddress == nil ? min(profile.wakeConfidenceScore, 0.2) : max(profile.wakeConfidenceScore, 0.55)
        profiles[deviceID] = profile
        saveProfiles(profiles)
    }

    func markAttemptStarted(deviceID: String) {
        var profiles = loadProfiles()
        guard var profile = profiles[deviceID] else { return }
        profile.lastWakeAttemptAt = Date()
        profiles[deviceID] = profile
        saveProfiles(profiles)
    }

    func markWakeSucceeded(
        deviceID: String,
        method: TVWakeMethod,
        reconnectLatencyMs: Int?
    ) {
        var profiles = loadProfiles()
        guard var profile = profiles[deviceID] else { return }
        profile.lastWakeSucceededAt = Date()
        profile.lastSuccessfulWakeMethod = method
        profile.preferredWakeStrategy = method
        profile.lastReconnectLatencyMs = reconnectLatencyMs
        profile.consecutiveWakeFailures = 0
        profile.lastFailureCategory = nil
        profile.wakeCapability = .verifiedSupported
        profile.requiresWakeSetup = false
        profile.wakeConfidenceScore = min(1.0, max(profile.wakeConfidenceScore, 0.72) + 0.08)
        profiles[deviceID] = profile
        saveProfiles(profiles)
    }

    func markWakeFailure(deviceID: String, category: TVWakeFailureCategory) {
        var profiles = loadProfiles()
        guard var profile = profiles[deviceID] else { return }
        profile.consecutiveWakeFailures += 1
        profile.lastFailureCategory = category
        profile.wakeConfidenceScore = max(0.05, profile.wakeConfidenceScore - 0.12)
        if category == .missingMAC || category == .invalidMAC {
            profile.requiresWakeSetup = true
            profile.wakeCapability = .setupRequired
        } else if profile.consecutiveWakeFailures >= 3 {
            profile.wakeCapability = .unreliable
        }
        profiles[deviceID] = profile
        saveProfiles(profiles)
    }

    func allProfiles() -> [String: TVWakeProfile] {
        loadProfiles()
    }

    private func loadProfiles() -> [String: TVWakeProfile] {
        guard let data = storage.data(forKey: storageKey) else { return [:] }
        return (try? JSONDecoder().decode([String: TVWakeProfile].self, from: data)) ?? [:]
    }

    private func saveProfiles(_ profiles: [String: TVWakeProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        storage.set(data, forKey: storageKey)
    }
}

private extension TVWakeCapabilityState {
    static func max(_ lhs: TVWakeCapabilityState, _ rhs: TVWakeCapabilityState) -> TVWakeCapabilityState {
        let rank: [TVWakeCapabilityState: Int] = [
            .setupRequired: 0,
            .unknown: 1,
            .likelySupported: 2,
            .unreliable: 3,
            .verifiedSupported: 4
        ]
        return (rank[lhs] ?? 0) >= (rank[rhs] ?? 0) ? lhs : rhs
    }
}
