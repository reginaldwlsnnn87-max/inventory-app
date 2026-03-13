import XCTest
@testable import Pulse_Remote

private final class MockReachabilityProbe: DeviceReachabilityProbing {
    private var responses: [Bool]

    init(responses: [Bool]) {
        self.responses = responses
    }

    func isReachable(profile: TVWakeProfile) async -> Bool {
        if responses.isEmpty {
            return false
        }
        return responses.removeFirst()
    }
}

@MainActor
final class WakeVerificationEngineTests: XCTestCase {
    func testReachabilitySignalReconnectsSuccessfully() async {
        let engine = WakeVerificationEngine(reachabilityProbe: MockReachabilityProbe(responses: [true]))
        let profile = TVWakeProfile(
            deviceID: "lg-living-room",
            displayName: "Living Room TV",
            macAddress: "AA:BB:CC:DD:EE:FF",
            lastKnownIP: "192.168.1.47"
        )
        var connected = false

        let outcome = await engine.verifyWake(
            profile: profile,
            policy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [1],
                rediscoveryMomentsMs: [],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 10,
                failureCooldownMs: 10
            ),
            startedAt: Date(),
            isConnected: { connected },
            reconnect: { _ in connected = true },
            rediscover: { _ in nil },
            sendRefresherWake: {},
            diagnostics: { _ in },
            attemptID: UUID(),
            deviceID: profile.deviceID
        )

        guard case .connected = outcome else {
            return XCTFail("Expected connected outcome, got \(outcome)")
        }
    }

    func testRediscoveryRecoversWhenLastKnownIPIsStale() async {
        let engine = WakeVerificationEngine(reachabilityProbe: MockReachabilityProbe(responses: [false, false]))
        let profile = TVWakeProfile(
            deviceID: "lg-bedroom",
            displayName: "Bedroom TV",
            macAddress: "AA:BB:CC:DD:EE:11",
            lastKnownIP: "192.168.1.10"
        )
        let rediscoveredDevice = TVDevice(
            id: profile.deviceID,
            name: profile.displayName,
            ip: "192.168.1.55",
            manufacturer: "LG",
            model: "C2",
            capabilities: Set(TVCapability.allCases),
            port: 3000,
            lastConnectedAt: Date(),
            wakeMACAddress: profile.macAddress
        )
        var connected = false
        var rediscoveryCalls = 0

        let outcome = await engine.verifyWake(
            profile: profile,
            policy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [1, 2],
                rediscoveryMomentsMs: [2],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 10,
                failureCooldownMs: 10
            ),
            startedAt: Date(),
            isConnected: { connected },
            reconnect: { candidate in
                if candidate?.ip == rediscoveredDevice.ip {
                    connected = true
                }
            },
            rediscover: { _ in
                rediscoveryCalls += 1
                return rediscoveredDevice
            },
            sendRefresherWake: {},
            diagnostics: { _ in },
            attemptID: UUID(),
            deviceID: profile.deviceID
        )

        XCTAssertEqual(rediscoveryCalls, 1)
        guard case .connected = outcome else {
            return XCTFail("Expected connected outcome, got \(outcome)")
        }
    }

    func testNoSignalsEndsAsUncertainNoWakeSignal() async {
        let engine = WakeVerificationEngine(reachabilityProbe: MockReachabilityProbe(responses: [false, false]))
        let profile = TVWakeProfile(
            deviceID: "lg-office",
            displayName: "Office TV",
            macAddress: "AA:BB:CC:DD:EE:22",
            lastKnownIP: "192.168.1.60"
        )

        let outcome = await engine.verifyWake(
            profile: profile,
            policy: TVWakeRetryPolicy(
                sendMomentsMs: [0],
                verificationMomentsMs: [1, 2],
                rediscoveryMomentsMs: [],
                ports: [9],
                refresherWakeIndex: nil,
                successCooldownMs: 10,
                failureCooldownMs: 10
            ),
            startedAt: Date(),
            isConnected: { false },
            reconnect: { _ in },
            rediscover: { _ in nil },
            sendRefresherWake: {},
            diagnostics: { _ in },
            attemptID: UUID(),
            deviceID: profile.deviceID
        )

        XCTAssertEqual(outcome, .uncertain(.noWakeSignal))
    }
}
