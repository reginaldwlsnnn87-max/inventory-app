import XCTest
@testable import Pulse_Remote

private final class WakeInMemoryKeyValueStore: TVKeyValueStore {
    private var values: [String: Any] = [:]

    func data(forKey defaultName: String) -> Data? {
        values[defaultName] as? Data
    }

    func string(forKey defaultName: String) -> String? {
        values[defaultName] as? String
    }

    func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
    }
}

private final class MockWakePacketSender: WakePacketSending {
    private(set) var resolveCount = 0
    private(set) var sendCount = 0

    func resolveEndpoints(for profile: TVWakeProfile, policy: TVWakeRetryPolicy) -> [TVWakeEndpoint] {
        resolveCount += 1
        return [TVWakeEndpoint(host: "255.255.255.255", port: 9)]
    }

    func sendWakeBurst(
        macAddress: String,
        endpoints: [TVWakeEndpoint],
        policy: TVWakeRetryPolicy,
        attemptID: UUID,
        diagnostics: @escaping (TVWakeDiagnosticEntry) async -> Void
    ) async throws -> Int {
        sendCount += 1
        return 1
    }
}

private final class MockWakeVerifier: WakeVerifying {
    private let delayNs: UInt64
    private let outcome: TVWakeVerificationOutcome
    private let alreadyReachable: Bool

    init(
        delayNs: UInt64 = 50_000_000,
        outcome: TVWakeVerificationOutcome = .uncertain(.noWakeSignal),
        alreadyReachable: Bool = false
    ) {
        self.delayNs = delayNs
        self.outcome = outcome
        self.alreadyReachable = alreadyReachable
    }

    func isLikelyAlreadyReachable(profile: TVWakeProfile) async -> Bool {
        alreadyReachable
    }

    func verifyWake(
        profile: TVWakeProfile,
        policy: TVWakeRetryPolicy,
        startedAt: Date,
        isConnected: @escaping @MainActor () -> Bool,
        reconnect: @escaping @MainActor (TVDevice?) async -> Void,
        rediscover: @escaping @MainActor (TVWakeProfile) async -> TVDevice?,
        sendRefresherWake: @escaping () async -> Void,
        diagnostics: @escaping (TVWakeDiagnosticEntry) async -> Void,
        attemptID: UUID,
        deviceID: String
    ) async -> TVWakeVerificationOutcome {
        try? await Task.sleep(nanoseconds: delayNs)
        return outcome
    }
}

@MainActor
final class WakeManagerTests: XCTestCase {
    func testDuplicateWakeRequestsForSameDeviceAreSuppressed() async throws {
        let storage = WakeInMemoryKeyValueStore()
        let store = DeviceWakeStore(storage: storage, storageKey: "wake.tests.\(UUID().uuidString)")
        let sender = MockWakePacketSender()
        let verifier = MockWakeVerifier(delayNs: 150_000_000)
        let diagnostics = WakeDiagnosticsLogger()
        let device = TVDevice(
            id: "lg-living-room",
            name: "Living Room TV",
            ip: "192.168.1.47",
            manufacturer: "LG",
            model: "C3",
            capabilities: Set(TVCapability.allCases),
            port: 3000,
            lastConnectedAt: Date(),
            wakeMACAddress: "AA:BB:CC:DD:EE:FF"
        )

        let manager = WakeManager(
            profileStore: store,
            packetSender: sender,
            verificationEngine: verifier,
            diagnostics: diagnostics,
            retryPolicy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [10],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 10,
                failureCooldownMs: 10
            ),
            resolveSelectedDevice: { device },
            isConnected: { false },
            reconnect: { _ in },
            rediscover: { _ in nil }
        )

        try await manager.wake(device: device)
        try await manager.wake(device: device)
        try? await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertEqual(sender.resolveCount, 1)
        XCTAssertEqual(sender.sendCount, 1)
    }

    func testMissingWakeMACFailsImmediately() async {
        let storage = WakeInMemoryKeyValueStore()
        let store = DeviceWakeStore(storage: storage, storageKey: "wake.tests.\(UUID().uuidString)")
        let sender = MockWakePacketSender()
        let verifier = MockWakeVerifier()
        let diagnostics = WakeDiagnosticsLogger()
        let device = TVDevice.manualLG(ip: "192.168.1.47")

        let manager = WakeManager(
            profileStore: store,
            packetSender: sender,
            verificationEngine: verifier,
            diagnostics: diagnostics,
            retryPolicy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [10],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 10,
                failureCooldownMs: 10
            ),
            resolveSelectedDevice: { device },
            isConnected: { false },
            reconnect: { _ in },
            rediscover: { _ in nil }
        )

        do {
            try await manager.wake(device: device)
            XCTFail("Expected invalidWakeMACAddress")
        } catch {
            guard case TVControllerError.invalidWakeMACAddress = error else {
                return XCTFail("Expected invalidWakeMACAddress, got \(error)")
            }
        }

        guard case .failure(let reason, _) = manager.currentStatus else {
            return XCTFail("Expected failure status")
        }
        XCTAssertEqual(reason, .setupNeeded)
        XCTAssertEqual(sender.sendCount, 0)
    }

    func testAlreadyReachableSkipsWakeBurstAndReconnects() async throws {
        let storage = WakeInMemoryKeyValueStore()
        let store = DeviceWakeStore(storage: storage, storageKey: "wake.tests.\(UUID().uuidString)")
        let sender = MockWakePacketSender()
        let verifier = MockWakeVerifier(alreadyReachable: true)
        let diagnostics = WakeDiagnosticsLogger()
        let device = TVDevice(
            id: "lg-bedroom",
            name: "Bedroom TV",
            ip: "192.168.1.55",
            manufacturer: "LG",
            model: "C2",
            capabilities: Set(TVCapability.allCases),
            port: 3000,
            lastConnectedAt: Date(),
            wakeMACAddress: "AA:BB:CC:DD:EE:FF"
        )

        var reconnectCount = 0
        var connected = false
        let manager = WakeManager(
            profileStore: store,
            packetSender: sender,
            verificationEngine: verifier,
            diagnostics: diagnostics,
            retryPolicy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [10],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 1000,
                failureCooldownMs: 10
            ),
            resolveSelectedDevice: { device },
            isConnected: { connected },
            reconnect: { _ in
                reconnectCount += 1
                connected = true
            },
            rediscover: { _ in nil }
        )

        try await manager.wake(device: device)
        try? await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertEqual(sender.sendCount, 0)
        XCTAssertEqual(reconnectCount, 1)
        guard case .success(let message) = manager.currentStatus else {
            return XCTFail("Expected success status")
        }
        XCTAssertTrue(message.contains("already awake"))
    }
}
