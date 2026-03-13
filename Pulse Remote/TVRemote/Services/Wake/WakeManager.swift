import Foundation

@MainActor
final class WakeManager {
    var onStatusChanged: ((TVWakeUIStatus) -> Void)?

    private let profileStore: DeviceWakeStore
    private let packetSender: WakePacketSending
    private let verificationEngine: WakeVerifying
    private let diagnostics: WakeDiagnosticsLogger
    private let retryPolicy: TVWakeRetryPolicy
    private let resolveSelectedDevice: @MainActor () -> TVDevice?
    private let isConnected: @MainActor () -> Bool
    private let reconnect: @MainActor (TVDevice?) async -> Void
    private let rediscover: @MainActor (TVWakeProfile) async -> TVDevice?

    private let reducer = TVWakeStateReducer()
    private var state: TVWakeState = .idle
    private var activeAttempt: TVWakeAttemptContext?
    private var activeTask: Task<Void, Never>?
    private var cooldownTask: Task<Void, Never>?
    private(set) var currentStatus: TVWakeUIStatus = .idle {
        didSet {
            guard oldValue != currentStatus else { return }
            onStatusChanged?(currentStatus)
        }
    }

    init(
        profileStore: DeviceWakeStore,
        packetSender: WakePacketSending,
        verificationEngine: WakeVerifying,
        diagnostics: WakeDiagnosticsLogger,
        retryPolicy: TVWakeRetryPolicy? = nil,
        resolveSelectedDevice: @escaping @MainActor () -> TVDevice?,
        isConnected: @escaping @MainActor () -> Bool,
        reconnect: @escaping @MainActor (TVDevice?) async -> Void,
        rediscover: @escaping @MainActor (TVWakeProfile) async -> TVDevice?
    ) {
        self.profileStore = profileStore
        self.packetSender = packetSender
        self.verificationEngine = verificationEngine
        self.diagnostics = diagnostics
        self.retryPolicy = retryPolicy ?? TVWakeRetryPolicy.default
        self.resolveSelectedDevice = resolveSelectedDevice
        self.isConnected = isConnected
        self.reconnect = reconnect
        self.rediscover = rediscover
    }

    func wake(device: TVDevice? = nil) async throws {
        let target = device ?? resolveSelectedDevice()
        guard let target else {
            throw TVControllerError.noDeviceSelected
        }

        if let activeAttempt, activeAttempt.deviceID == target.id, !state.isTerminal {
            emitCurrentStatus()
            return
        }

        cancelCurrentAttempt(resetStatus: false)

        if isConnected() {
            finishSuccess(message: "TV is already on.", reconnectLatencyMs: nil)
            return
        }

        let network = TVLocalIPv4Resolver.current()
        profileStore.upsert(from: target, network: network)
        var profile = profileStore.profile(for: target.id) ?? TVWakeProfile.from(device: target, network: network)
        if let wakeMACAddress = target.wakeMACAddress {
            profile.macAddress = wakeMACAddress
            profile.requiresWakeSetup = false
        }

        guard let rawMAC = profile.macAddress else {
            finishFailure(category: .missingMAC)
            throw TVControllerError.invalidWakeMACAddress
        }

        guard let normalizedMAC = WakeOnLANService.normalizedMACAddress(rawMAC) else {
            finishFailure(category: .invalidMAC)
            throw TVControllerError.invalidWakeMACAddress
        }

        profile.macAddress = normalizedMAC
        profile.lastKnownIP = target.ip
        profile.displayName = target.name
        profileStore.updateWakeMACAddress(normalizedMAC, for: target.id, displayName: target.name)
        profileStore.upsert(from: TVDevice(
            id: target.id,
            name: target.name,
            ip: target.ip,
            manufacturer: target.manufacturer,
            model: target.model,
            capabilities: target.capabilities,
            port: target.port,
            lastConnectedAt: target.lastConnectedAt,
            wakeMACAddress: normalizedMAC
        ), network: network)
        profile = profileStore.profile(for: target.id) ?? profile
        profileStore.markAttemptStarted(deviceID: target.id)

        let attempt = TVWakeAttemptContext(
            attemptID: UUID(),
            deviceID: target.id,
            startedAt: Date(),
            profile: profile,
            state: .idle,
            endpoints: []
        )
        activeAttempt = attempt
        transition(.startPreparing, startedAt: attempt.startedAt)

        activeTask = Task { @MainActor [weak self] in
            await self?.runAttempt(attempt)
        }
    }

    func recordSeenDevice(_ device: TVDevice) {
        profileStore.upsert(from: device, network: TVLocalIPv4Resolver.current())
    }

    func updateWakeMACAddress(_ macAddress: String?, for deviceID: String, displayName: String?) {
        profileStore.updateWakeMACAddress(macAddress, for: deviceID, displayName: displayName)
    }

    func handleConnectionStateChanged(_ connectionState: TVConnectionState) {
        guard let activeAttempt else { return }
        guard activeAttempt.deviceID == resolveSelectedDevice()?.id ?? activeAttempt.deviceID else { return }
        guard connectionState.isConnected else { return }

        finishSuccess(
            message: "TV is awake and connected.",
            reconnectLatencyMs: elapsedMs(since: activeAttempt.startedAt)
        )
    }

    func diagnosticsSummary(for deviceID: String?) -> String? {
        guard let deviceID else { return nil }
        return diagnostics.latestSummary(for: deviceID)
    }

    func cancelWake(resetStatus: Bool = true) {
        cancelCurrentAttempt(resetStatus: resetStatus)
    }

    private func runAttempt(_ initialAttempt: TVWakeAttemptContext) async {
        guard activeAttempt?.attemptID == initialAttempt.attemptID else { return }
        var attempt = initialAttempt

        do {
            if await verificationEngine.isLikelyAlreadyReachable(profile: attempt.profile) {
                diagnostics.record(
                    TVWakeDiagnosticEntry(
                        attemptID: attempt.attemptID,
                        deviceID: attempt.deviceID,
                        timestamp: Date(),
                        event: "wake_preflight_reachable",
                        metadata: ["host": attempt.profile.lastKnownIP ?? ""]
                    )
                )

                transition(.startProbing, startedAt: attempt.startedAt)
                transition(.startReconnecting, startedAt: attempt.startedAt)
                await reconnect(nil)

                if isConnected() {
                    finishSuccess(
                        message: "TV is already awake and connected.",
                        reconnectLatencyMs: elapsedMs(since: attempt.startedAt)
                    )
                    return
                }

                finishUncertain(category: .sessionRestoreFailed)
                return
            }

            transition(.startSendingWake, startedAt: attempt.startedAt)
            let endpoints = packetSender.resolveEndpoints(for: attempt.profile, policy: retryPolicy)
            attempt.endpoints = endpoints
            activeAttempt = attempt

            diagnostics.record(
                TVWakeDiagnosticEntry(
                    attemptID: attempt.attemptID,
                    deviceID: attempt.deviceID,
                    timestamp: Date(),
                    event: "wake_attempt_started",
                    metadata: [
                        "device_name": attempt.profile.displayName,
                        "endpoint_count": String(endpoints.count)
                    ]
                )
            )

            let sentCount = try await packetSender.sendWakeBurst(
                macAddress: attempt.profile.macAddress ?? "",
                endpoints: endpoints,
                policy: retryPolicy,
                attemptID: attempt.attemptID
            ) { [weak self] entry in
                self?.diagnostics.record(
                    TVWakeDiagnosticEntry(
                        attemptID: entry.attemptID,
                        deviceID: attempt.deviceID,
                        timestamp: entry.timestamp,
                        event: entry.event,
                        metadata: entry.metadata
                    )
                )
            }

            diagnostics.record(
                TVWakeDiagnosticEntry(
                    attemptID: attempt.attemptID,
                    deviceID: attempt.deviceID,
                    timestamp: Date(),
                    event: "wake_packets_complete",
                    metadata: ["sent_count": String(sentCount)]
                )
            )

            transition(.finishSendingWake, startedAt: attempt.startedAt)

            let outcome = await verificationEngine.verifyWake(
                profile: attempt.profile,
                policy: retryPolicy,
                startedAt: attempt.startedAt,
                isConnected: { [weak self] in
                    self?.isConnected() ?? false
                },
                reconnect: { [weak self] rediscoveredDevice in
                    guard let self else { return }
                    self.transition(.startProbing, startedAt: attempt.startedAt)
                    self.transition(.startReconnecting, startedAt: attempt.startedAt)
                    await self.reconnect(rediscoveredDevice)
                },
                rediscover: { [weak self] profile in
                    guard let self else { return nil }
                    return await self.rediscover(profile)
                },
                sendRefresherWake: { [weak self] in
                    guard let self else { return }
                    _ = try? await self.packetSender.sendWakeBurst(
                        macAddress: attempt.profile.macAddress ?? "",
                        endpoints: endpoints,
                        policy: TVWakeRetryPolicy(
                            sendMomentsMs: [0],
                            verificationMomentsMs: [],
                            rediscoveryMomentsMs: [],
                            ports: self.retryPolicy.ports,
                            refresherWakeIndex: nil,
                            successCooldownMs: self.retryPolicy.successCooldownMs,
                            failureCooldownMs: self.retryPolicy.failureCooldownMs
                        ),
                        attemptID: attempt.attemptID
                    ) { entry in
                        self.diagnostics.record(
                            TVWakeDiagnosticEntry(
                                attemptID: entry.attemptID,
                                deviceID: attempt.deviceID,
                                timestamp: entry.timestamp,
                                event: entry.event,
                                metadata: entry.metadata
                            )
                        )
                    }
                },
                diagnostics: { [weak self] entry in
                    self?.diagnostics.record(entry)
                },
                attemptID: attempt.attemptID,
                deviceID: attempt.deviceID
            )

            guard activeAttempt?.attemptID == attempt.attemptID else { return }

            switch outcome {
            case let .connected(latencyMs):
                finishSuccess(message: "TV is awake and connected.", reconnectLatencyMs: latencyMs)
            case let .uncertain(category):
                finishUncertain(category: category)
            case .cancelled:
                cancelCurrentAttempt(resetStatus: true)
            }
        } catch let error as TVControllerError {
            let category: TVWakeFailureCategory
            switch error {
            case .invalidWakeMACAddress:
                category = .invalidMAC
            case .localNetworkPermissionDenied:
                category = .localNetworkUnavailable
            case .networkFailure:
                category = .packetSendFailed
            default:
                category = .unknown
            }
            finishFailure(category: category)
        } catch {
            finishFailure(category: .unknown)
        }
    }

    private func finishSuccess(message: String, reconnectLatencyMs: Int?) {
        guard let attempt = activeAttempt else {
            currentStatus = .success(message: message)
            return
        }

        transition(.reconnectSucceeded, startedAt: attempt.startedAt)
        profileStore.markWakeSucceeded(
            deviceID: attempt.deviceID,
            method: attempt.profile.preferredWakeStrategy ?? .combinedBurst,
            reconnectLatencyMs: reconnectLatencyMs
        )
        currentStatus = .success(message: message)
        completeAndCooldown(afterMs: retryPolicy.successCooldownMs)
    }

    private func finishUncertain(category: TVWakeFailureCategory?) {
        guard let attempt = activeAttempt else {
            currentStatus = .uncertain(message: "TV may still be waking.", suggestedAction: .retry)
            return
        }
        transition(.becomeUncertain(category), startedAt: attempt.startedAt)
        profileStore.markWakeFailure(deviceID: attempt.deviceID, category: category ?? .noWakeSignal)
        currentStatus = .uncertain(
            message: "TV may still be waking. If needed, try again in a moment.",
            suggestedAction: .retry
        )
        completeAndCooldown(afterMs: retryPolicy.failureCooldownMs)
    }

    private func finishFailure(category: TVWakeFailureCategory) {
        if let attempt = activeAttempt {
            transition(.fail(category), startedAt: attempt.startedAt)
            profileStore.markWakeFailure(deviceID: attempt.deviceID, category: category)
        } else {
            state = reducer.reduce(state: state, event: .fail(category))
        }

        currentStatus = .failure(
            reason: mapUserFacingReason(for: category),
            suggestedAction: suggestedAction(for: category)
        )
        completeAndCooldown(afterMs: retryPolicy.failureCooldownMs)
    }

    private func completeAndCooldown(afterMs delayMs: Int) {
        activeTask?.cancel()
        activeTask = nil
        activeAttempt = nil
        transition(.enterCooldown, startedAt: Date())
        cooldownTask?.cancel()
        cooldownTask = Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: UInt64(max(0, delayMs)) * 1_000_000)
            self.state = self.reducer.reduce(state: self.state, event: .reset)
            self.currentStatus = .idle
        }
    }

    private func cancelCurrentAttempt(resetStatus: Bool) {
        activeTask?.cancel()
        activeTask = nil
        activeAttempt = nil
        cooldownTask?.cancel()
        cooldownTask = nil
        state = reducer.reduce(state: state, event: .reset)
        if resetStatus {
            currentStatus = .idle
        }
    }

    private func transition(_ event: TVWakeEvent, startedAt: Date) {
        state = reducer.reduce(state: state, event: event)
        switch state {
        case .idle, .cooldown:
            break
        case .preparing:
            currentStatus = .inProgress(phase: .preparing, startedAt: startedAt)
        case .sendingWake:
            currentStatus = .inProgress(phase: .sending, startedAt: startedAt)
        case .awaitingNetwork, .probing:
            currentStatus = .inProgress(phase: .checking, startedAt: startedAt)
        case .reconnecting:
            currentStatus = .inProgress(phase: .reconnecting, startedAt: startedAt)
        case .success, .uncertain, .failure:
            break
        }
    }

    private func emitCurrentStatus() {
        onStatusChanged?(currentStatus)
    }

    private func mapUserFacingReason(for category: TVWakeFailureCategory) -> TVWakeUserFacingReason {
        switch category {
        case .missingMAC, .invalidMAC:
            return .setupNeeded
        case .packetSendFailed, .localNetworkUnavailable:
            return .networkIssue
        case .noWakeSignal:
            return .tvNotReachable
        case .sessionRestoreFailed:
            return .unsupportedConfiguration
        case .alreadyAwake, .unknown:
            return .unknown
        }
    }

    private func suggestedAction(for category: TVWakeFailureCategory) -> TVWakeSuggestedAction? {
        switch category {
        case .missingMAC, .invalidMAC:
            return .openWakeSetup
        case .packetSendFailed, .localNetworkUnavailable, .noWakeSignal, .unknown:
            return .retry
        case .sessionRestoreFailed:
            return .reconnect
        case .alreadyAwake:
            return nil
        }
    }

    private func elapsedMs(since startedAt: Date) -> Int {
        max(0, Int((Date().timeIntervalSince(startedAt) * 1000).rounded()))
    }
}
