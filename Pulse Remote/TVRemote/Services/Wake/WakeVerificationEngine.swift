import Foundation

protocol WakeVerifying: AnyObject {
    func isLikelyAlreadyReachable(profile: TVWakeProfile) async -> Bool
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
    ) async -> TVWakeVerificationOutcome
}

final class WakeVerificationEngine: WakeVerifying {
    private let reachabilityProbe: DeviceReachabilityProbing

    init(reachabilityProbe: DeviceReachabilityProbing = DeviceReachabilityProbe()) {
        self.reachabilityProbe = reachabilityProbe
    }

    func isLikelyAlreadyReachable(profile: TVWakeProfile) async -> Bool {
        await reachabilityProbe.isReachable(profile: profile)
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
        var previousMoment = 0

        for (index, moment) in policy.verificationMomentsMs.enumerated() {
            let delayMs = max(0, moment - previousMoment)
            if delayMs > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            }
            previousMoment = moment

            if Task.isCancelled {
                return .cancelled
            }

            if isConnected() {
                return .connected(latencyMs: Self.elapsedMs(since: startedAt))
            }

            await diagnostics(
                TVWakeDiagnosticEntry(
                    attemptID: attemptID,
                    deviceID: deviceID,
                    timestamp: Date(),
                    event: "wake_probe",
                    metadata: ["moment_ms": String(moment)]
                )
            )

            if await reachabilityProbe.isReachable(profile: profile) {
                await diagnostics(
                    TVWakeDiagnosticEntry(
                        attemptID: attemptID,
                        deviceID: deviceID,
                        timestamp: Date(),
                        event: "wake_reachable_signal",
                        metadata: ["moment_ms": String(moment)]
                    )
                )
                await reconnect(nil)

                if isConnected() {
                    return .connected(latencyMs: Self.elapsedMs(since: startedAt))
                }

                return .uncertain(.sessionRestoreFailed)
            }

            if policy.rediscoveryMomentsMs.contains(moment),
               let rediscoveredDevice = await rediscover(profile) {
                await diagnostics(
                    TVWakeDiagnosticEntry(
                        attemptID: attemptID,
                        deviceID: deviceID,
                        timestamp: Date(),
                        event: "wake_rediscovered",
                        metadata: [
                            "moment_ms": String(moment),
                            "rediscovered_ip": rediscoveredDevice.ip,
                            "rediscovered_id": rediscoveredDevice.id
                        ]
                    )
                )
                await reconnect(rediscoveredDevice)

                if isConnected() {
                    return .connected(latencyMs: Self.elapsedMs(since: startedAt))
                }

                return .uncertain(.sessionRestoreFailed)
            }

            if policy.refresherWakeIndex == index {
                await diagnostics(
                    TVWakeDiagnosticEntry(
                        attemptID: attemptID,
                        deviceID: deviceID,
                        timestamp: Date(),
                        event: "wake_refresher_burst",
                        metadata: ["moment_ms": String(moment)]
                    )
                )
                await sendRefresherWake()
            }
        }

        return .uncertain(.noWakeSignal)
    }

    private static func elapsedMs(since startedAt: Date) -> Int {
        max(0, Int((Date().timeIntervalSince(startedAt) * 1000).rounded()))
    }
}
