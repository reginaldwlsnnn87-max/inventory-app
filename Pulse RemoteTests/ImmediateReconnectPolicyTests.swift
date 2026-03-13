import XCTest
@testable import Pulse_Remote

final class ImmediateReconnectPolicyTests: XCTestCase {
    func testRejectsReconnectWhenScheduledReconnectAlreadyExists() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)

        let allowed = policy.beginRequest(
            now: Date(),
            hasInFlightTask: false,
            hasScheduledReconnect: true,
            isConnected: false,
            isConnectionStateInFlight: false
        )

        XCTAssertFalse(allowed)
    }

    func testRejectsReconnectDuringCooldownWindow() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)
        let baseDate = Date(timeIntervalSince1970: 1_000)

        XCTAssertTrue(
            policy.beginRequest(
                now: baseDate,
                hasInFlightTask: false,
                hasScheduledReconnect: false,
                isConnected: false,
                isConnectionStateInFlight: false
            )
        )

        let allowedSecondAttempt = policy.beginRequest(
            now: baseDate.addingTimeInterval(0.4),
            hasInFlightTask: false,
            hasScheduledReconnect: false,
            isConnected: false,
            isConnectionStateInFlight: false
        )

        XCTAssertFalse(allowedSecondAttempt)
    }

    func testAllowsReconnectAfterCooldownExpires() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)
        let baseDate = Date(timeIntervalSince1970: 2_000)

        XCTAssertTrue(
            policy.beginRequest(
                now: baseDate,
                hasInFlightTask: false,
                hasScheduledReconnect: false,
                isConnected: false,
                isConnectionStateInFlight: false
            )
        )

        let allowedSecondAttempt = policy.beginRequest(
            now: baseDate.addingTimeInterval(1.2),
            hasInFlightTask: false,
            hasScheduledReconnect: false,
            isConnected: false,
            isConnectionStateInFlight: false
        )

        XCTAssertTrue(allowedSecondAttempt)
    }

    func testRejectsReconnectWhenConnectionAlreadyInFlight() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)

        let allowed = policy.beginRequest(
            now: Date(),
            hasInFlightTask: false,
            hasScheduledReconnect: false,
            isConnected: false,
            isConnectionStateInFlight: true
        )

        XCTAssertFalse(allowed)
    }

    func testForcedReconnectAllowsRecoveryWhilePreviouslyConnected() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)

        let allowed = policy.beginForcedRequest(
            now: Date(),
            hasInFlightTask: false,
            hasScheduledReconnect: false,
            isConnectionStateInFlight: false
        )

        XCTAssertTrue(allowed)
    }

    func testForcedReconnectStillHonorsCooldownAndInFlightGuards() {
        var policy = ImmediateReconnectPolicy(cooldown: 1.0)
        let baseDate = Date(timeIntervalSince1970: 3_000)

        XCTAssertTrue(
            policy.beginForcedRequest(
                now: baseDate,
                hasInFlightTask: false,
                hasScheduledReconnect: false,
                isConnectionStateInFlight: false
            )
        )

        XCTAssertFalse(
            policy.beginForcedRequest(
                now: baseDate.addingTimeInterval(0.4),
                hasInFlightTask: false,
                hasScheduledReconnect: false,
                isConnectionStateInFlight: false
            )
        )

        XCTAssertFalse(
            policy.beginForcedRequest(
                now: baseDate.addingTimeInterval(1.2),
                hasInFlightTask: true,
                hasScheduledReconnect: false,
                isConnectionStateInFlight: false
            )
        )
    }
}
