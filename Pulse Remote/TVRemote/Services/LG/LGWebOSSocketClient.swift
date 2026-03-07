import Foundation
import CoreGraphics
import os

enum LGWebOSSocketError: LocalizedError {
    case invalidAddress
    case notConnected
    case requestTimedOut
    case invalidResponse
    case registrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return "Could not build a valid webOS socket URL."
        case .notConnected:
            return "Socket is not connected to a TV."
        case .requestTimedOut:
            return "TV did not respond in time."
        case .invalidResponse:
            return "TV returned an unexpected response."
        case let .registrationFailed(message):
            return message
        }
    }
}

@MainActor
final class LGWebOSSocketClient {
    typealias JSON = [String: Any]

    private actor SocketTextSendCoordinator {
        // URLSessionWebSocketTask sends are serialized here so high-frequency
        // pointer traffic does not interleave unpredictably on the main actor.
        func send(_ text: String, over task: URLSessionWebSocketTask) async throws {
            try await task.send(.string(text))
        }
    }

    private enum JSONCodec {
        // JSON encoding/decoding is CPU work only; keep it off the main actor so
        // connection and pointer state updates stay responsive under load.
        private static let encodeQueue = DispatchQueue(
            label: "com.reggieboi.pulseremote.socket.encode",
            qos: .userInitiated
        )
        private static let decodeQueue = DispatchQueue(
            label: "com.reggieboi.pulseremote.socket.decode",
            qos: .userInitiated
        )

        static func encode(_ dictionary: JSON) async throws -> String {
            try await withCheckedThrowingContinuation { continuation in
                encodeQueue.async {
                    do {
                        let data = try JSONSerialization.data(withJSONObject: dictionary)
                        guard let text = String(data: data, encoding: .utf8) else {
                            continuation.resume(throwing: LGWebOSSocketError.invalidResponse)
                            return
                        }
                        continuation.resume(returning: text)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        }

        static func decode(_ message: URLSessionWebSocketTask.Message) async throws -> JSON {
            try await withCheckedThrowingContinuation { continuation in
                decodeQueue.async {
                    do {
                        let data: Data
                        switch message {
                        case let .string(text):
                            data = Data(text.utf8)
                        case let .data(binary):
                            data = binary
                        @unknown default:
                            continuation.resume(returning: [:])
                            return
                        }

                        guard let json = try JSONSerialization.jsonObject(with: data) as? JSON else {
                            continuation.resume(throwing: LGWebOSSocketError.invalidResponse)
                            return
                        }
                        continuation.resume(returning: json)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        }
    }

    private struct PendingResponse {
        let continuation: CheckedContinuation<JSON, Error>
        var timeoutTask: Task<Void, Never>?
    }

    var onPairingPrompt: (() -> Void)?
    var onDisconnected: ((String?) -> Void)?
    var onPointerMetrics: ((TVPointerTransportMetrics) -> Void)?
    var onControlSendTimeout: (() -> Void)?

    private let session: URLSession
    private var socketTask: URLSessionWebSocketTask?
    private var pointerSocketTask: URLSessionWebSocketTask?
    private var pointerSocketPath: String?
    private var receiveTask: Task<Void, Never>?
    private var pointerMoveLoopTask: Task<Void, Never>?
    private var nextRequestNumber = 0
    private var pendingPointerDelta = CGPoint.zero
    private var pointerRemainder = CGPoint.zero
    private var latestPointerInputTimestamp: TimeInterval = 0
    private var pointerMetricsWindowStartedAt = Date()
    private var pointerInputEventsInWindow = 0
    private var pointerSendEventsInWindow = 0
    private var pointerLatencySamplesInWindow = 0
    private var pointerLatencyTotalInWindow: TimeInterval = 0
    private var pointerDroppedEventsInWindow = 0
    private var pointerDuplicateSendsInWindow = 0
    private var lastPointerSendUptime: TimeInterval = 0
    private var pointerSocketOpenedUptime: TimeInterval = 0
    private var lastPointerSentDelta = CGPoint.zero
    private var hasLoggedPointerInputInSession = false
    private var isPointerFlushInFlight = false
    private var hasFreshPointerInput = false
    private var pointerIdleLoopTicks = 0
    private let pointerCoalesceInterval: TimeInterval = 1.0 / 60.0
    private let pointerMicroNudgeInterval: TimeInterval = 1.0 / 30.0
    private let pointerMicroNudgeThreshold: CGFloat = 0.52
    private let pointerMetricsWindow: TimeInterval = 2.0
    private let pointerLoopIdleStopTicks = 36
    private let pointerSocketInactivityRefreshInterval: TimeInterval = 20.0
    private let pointerSocketMaxLifetime: TimeInterval = 9 * 60.0
    private let controlSendTimeout: TimeInterval = 1.8
    private let pointerSendTimeout: TimeInterval = 1.1
    private let pointerLogger = Logger(subsystem: "com.reggieboi.pulseremote", category: "Pointer")
    private let socketLogger = Logger(subsystem: "com.reggieboi.pulseremote", category: "Socket")
    private let controlSendCoordinator = SocketTextSendCoordinator()
    private let pointerSendCoordinator = SocketTextSendCoordinator()

    private var registerRequestID: String?
    private var registerContinuation: CheckedContinuation<String, Error>?
    private var registerTimeoutTask: Task<Void, Never>?
    private var hasAnnouncedPairingPrompt = false
    private var pendingResponses: [String: PendingResponse] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    func connect(host: String, port: Int = 3000, secure: Bool = false) throws {
        disconnect(emitEvent: false)

        var components = URLComponents()
        components.scheme = secure ? "wss" : "ws"
        components.host = normalizedHost(host)
        components.port = port
        guard let url = components.url else {
            throw LGWebOSSocketError.invalidAddress
        }

        let task = session.webSocketTask(with: url)
        socketTask = task
        task.resume()
        startReceiveLoop(for: task)
    }

    func register(existingClientKey: String?, timeout: TimeInterval = 30) async throws -> String {
        guard socketTask != nil else {
            throw LGWebOSSocketError.notConnected
        }

        let requestID = nextRequestID(prefix: "register")
        registerRequestID = requestID
        registerTimeoutTask?.cancel()
        hasAnnouncedPairingPrompt = false

        let envelope = registerPayload(requestID: requestID, existingClientKey: existingClientKey)
        let clampedTimeout = min(max(timeout, 1.2), 45)
        return try await withCheckedThrowingContinuation { continuation in
            registerContinuation = continuation
            registerTimeoutTask = Task.detached { [weak self] in
                let timeoutNanoseconds = UInt64(clampedTimeout * 1_000_000_000)
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                await self?.handleRegistrationTimeout()
            }

            Task.detached { [weak self] in
                guard let self else {
                    continuation.resume(throwing: LGWebOSSocketError.notConnected)
                    return
                }
                do {
                    try await self.send(dictionary: envelope)
                } catch {
                    await self.completeRegistration(with: .failure(error))
                }
            }
        }
    }

    func prewarmPointerSocket() async throws {
        try await ensurePointerSocketConnected()
    }

    func sendPing(timeout: TimeInterval = 1.0) async -> Bool {
        guard let socketTask else { return false }
        let clampedTimeout = min(max(timeout, 0.35), 4.0)

        return await withCheckedContinuation { continuation in
            let completionGate = LGPingCompletionGate()
            let finish: (Bool) -> Void = { success in
                guard completionGate.tryComplete() else { return }
                continuation.resume(returning: success)
            }

            socketTask.sendPing { error in
                finish(error == nil)
            }

            Task {
                let timeoutNanoseconds = UInt64(clampedTimeout * 1_000_000_000)
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                finish(false)
            }
        }
    }

    func request(
        uri: String,
        payload: JSON? = nil,
        timeout: TimeInterval = 12
    ) async throws -> JSON {
        guard socketTask != nil else {
            throw LGWebOSSocketError.notConnected
        }

        let requestID = nextRequestID(prefix: "req")
        var body: JSON = [
            "id": requestID,
            "type": "request",
            "uri": uri
        ]
        if let payload {
            body["payload"] = payload
        }
        let envelope = body

        let clampedTimeout = min(max(timeout, 0.8), 20)

        return try await withCheckedThrowingContinuation { continuation in
            let timeoutTask = Task.detached { [weak self] in
                let timeoutNanoseconds = UInt64(clampedTimeout * 1_000_000_000)
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                await self?.completePendingResponse(
                    for: requestID,
                    with: .failure(LGWebOSSocketError.requestTimedOut)
                )
            }

            pendingResponses[requestID] = PendingResponse(
                continuation: continuation,
                timeoutTask: timeoutTask
            )

            Task.detached { [weak self] in
                guard let self else {
                    continuation.resume(throwing: LGWebOSSocketError.notConnected)
                    return
                }
                do {
                    try await self.send(dictionary: envelope)
                } catch {
                    await self.completePendingResponse(for: requestID, with: .failure(error))
                }
            }
        }
    }

    func sendPointerButton(_ name: String) async throws {
        let payload = "type:button\nname:\(name)\n\n"
        try await sendPointerMessageWithReconnect(payload)
    }

    func sendPointerClick() async throws {
        // Ensure latest movement is delivered before click so tap targets line up with cursor.
        for _ in 0 ..< 3 where isPointerFlushInFlight {
            try? await Task.sleep(nanoseconds: 1_500_000)
        }
        await flushPendingPointerMove()
        try? await Task.sleep(nanoseconds: 8_000_000)

        // Use true pointer click first so playback surfaces interpret this as cursor tap
        // instead of remote "OK/ENTER" focus activation.
        // Fall back to ENTER for firmware that rejects pointer click payloads.
        do {
            pointerLogger.debug("Pointer click dispatch via type:click")
            try await sendPointerMessageWithReconnect("type:click\n\n")
        } catch {
            pointerLogger.debug("Pointer click fallback via ENTER")
            try await sendPointerButton("ENTER")
        }
    }

    func enqueuePointerMove(dx: Double, dy: Double, inputTimestamp: TimeInterval) {
        guard dx.isFinite, dy.isFinite else { return }
        guard abs(dx) > 0.0001 || abs(dy) > 0.0001 else { return }

        if abs(pendingPointerDelta.x) > 0.0001 || abs(pendingPointerDelta.y) > 0.0001 {
            pointerDroppedEventsInWindow += 1
        }
        pendingPointerDelta.x += dx
        pendingPointerDelta.y += dy
        latestPointerInputTimestamp = max(latestPointerInputTimestamp, inputTimestamp)
        pointerInputEventsInWindow += 1
        hasFreshPointerInput = true
        if !hasLoggedPointerInputInSession {
            hasLoggedPointerInputInSession = true
            pointerLogger.debug("Pointer input stream active")
        }

        if pointerMoveLoopTask == nil {
            pointerIdleLoopTicks = 0
            pointerMoveLoopTask = Task.detached { [weak self] in
                guard let self else { return }
                await self.runPointerMoveLoopDriver()
            }
        }
    }

    func disconnect(emitEvent: Bool = true, reason: String? = nil) {
        receiveTask?.cancel()
        receiveTask = nil
        pointerMoveLoopTask?.cancel()
        pointerMoveLoopTask = nil

        pointerSocketTask?.cancel(with: .goingAway, reason: nil)
        pointerSocketTask = nil
        pointerSocketPath = nil
        pointerSocketOpenedUptime = 0
        pendingPointerDelta = .zero
        pointerRemainder = .zero
        latestPointerInputTimestamp = 0
        lastPointerSendUptime = 0
        lastPointerSentDelta = .zero
        isPointerFlushInFlight = false
        hasFreshPointerInput = false
        pointerIdleLoopTicks = 0
        pointerMetricsWindowStartedAt = Date()
        pointerInputEventsInWindow = 0
        pointerSendEventsInWindow = 0
        pointerLatencySamplesInWindow = 0
        pointerLatencyTotalInWindow = 0
        pointerDroppedEventsInWindow = 0
        pointerDuplicateSendsInWindow = 0
        hasLoggedPointerInputInSession = false

        socketTask?.cancel(with: .goingAway, reason: nil)
        socketTask = nil

        if let pendingRegister = registerContinuation {
            registerContinuation = nil
            registerTimeoutTask?.cancel()
            registerTimeoutTask = nil
            if let reason, !reason.isEmpty {
                pendingRegister.resume(throwing: LGWebOSSocketError.registrationFailed(reason))
            } else {
                // Internal reconnect/endpoint fallback can cancel a stale registration handshake.
                // Treat as cancellation so callers can retry without surfacing a hard failure.
                pendingRegister.resume(throwing: CancellationError())
            }
        }
        registerRequestID = nil
        hasAnnouncedPairingPrompt = false

        let pending = pendingResponses.values
        pendingResponses.removeAll()
        for var pendingResponse in pending {
            pendingResponse.timeoutTask?.cancel()
            pendingResponse.timeoutTask = nil
            pendingResponse.continuation.resume(throwing: LGWebOSSocketError.notConnected)
        }

        if emitEvent {
            onDisconnected?(reason)
        }
    }

    private func send(dictionary: JSON) async throws {
        guard let socketTask else {
            throw LGWebOSSocketError.notConnected
        }

        let text = try await JSONCodec.encode(dictionary)
        try await sendTextWithTimeout(
            text,
            over: socketTask,
            coordinator: controlSendCoordinator,
            timeout: controlSendTimeout
        )
    }

    private func ensurePointerSocketConnected() async throws {
        guard socketTask != nil else {
            throw LGWebOSSocketError.notConnected
        }

        refreshPointerSocketIfNeeded()

        if pointerSocketTask == nil {
            let response = try await request(uri: "ssap://com.webos.service.networkinput/getPointerInputSocket")
            guard
                let payload = response["payload"] as? JSON,
                let socketPath = payload["socketPath"] as? String,
                !socketPath.isEmpty,
                let pointerURL = URL(string: socketPath)
            else {
                throw LGWebOSSocketError.invalidResponse
            }

            let task = session.webSocketTask(with: pointerURL)
            pointerSocketTask = task
            pointerSocketPath = socketPath
            pointerSocketOpenedUptime = ProcessInfo.processInfo.systemUptime
            task.resume()
        }
    }

    private func runPointerMoveLoopDriver() async {
        while !Task.isCancelled {
            do {
                try await Task.sleep(nanoseconds: UInt64(pointerCoalesceInterval * 1_000_000_000))
            } catch {
                break
            }
            let shouldContinue = await processPointerLoopTick()
            guard shouldContinue else { return }
        }
    }

    private func processPointerLoopTick() async -> Bool {
        await flushPendingPointerMove()
        maybeLogPointerMetrics()

        let isIdle = !hasFreshPointerInput
            && abs(pendingPointerDelta.x) < 0.0001
            && abs(pendingPointerDelta.y) < 0.0001
            && abs(pointerRemainder.x) < 0.0001
            && abs(pointerRemainder.y) < 0.0001
        if isIdle {
            pointerIdleLoopTicks += 1
            if pointerIdleLoopTicks >= pointerLoopIdleStopTicks {
                pointerMoveLoopTask = nil
                return false
            }
        } else {
            pointerIdleLoopTicks = 0
        }
        return true
    }

    private func flushPendingPointerMove() async {
        guard !isPointerFlushInFlight else { return }
        isPointerFlushInFlight = true
        defer { isPointerFlushInFlight = false }

        let totalX = pendingPointerDelta.x + pointerRemainder.x
        let totalY = pendingPointerDelta.y + pointerRemainder.y
        pendingPointerDelta = .zero

        let roundedX = totalX.rounded(.toNearestOrAwayFromZero)
        let roundedY = totalY.rounded(.toNearestOrAwayFromZero)

        var dx = Int(roundedX)
        var dy = Int(roundedY)

        // Prevent tiny, slow drags from feeling "stuck" due to integer quantization.
        // If there is meaningful accumulated movement but it rounds to zero for too long,
        // emit a 1px nudge on the dominant axis to keep cursor motion continuous.
        if dx == 0, dy == 0 {
            let now = ProcessInfo.processInfo.systemUptime
            let sinceLastSend = now - lastPointerSendUptime
            if hasFreshPointerInput,
               sinceLastSend >= pointerMicroNudgeInterval,
               (abs(totalX) >= pointerMicroNudgeThreshold || abs(totalY) >= pointerMicroNudgeThreshold) {
                if abs(totalX) >= abs(totalY) {
                    dx = totalX >= 0 ? 1 : -1
                } else {
                    dy = totalY >= 0 ? 1 : -1
                }
            } else {
                pointerRemainder = CGPoint(x: totalX, y: totalY)
                return
            }
        }

        // Micro nudges must not leave a remainder that flips sign on the next frame,
        // otherwise the cursor can jitter back and forth with no fresh input.
        if abs(dx) == 1 || abs(dy) == 1,
           abs(totalX) < 1,
           abs(totalY) < 1 {
            pointerRemainder = .zero
        } else {
            pointerRemainder = CGPoint(
                x: totalX - CGFloat(dx),
                y: totalY - CGFloat(dy)
            )
        }

        if dx == Int(lastPointerSentDelta.x),
           dy == Int(lastPointerSentDelta.y),
           !hasFreshPointerInput {
            pointerDuplicateSendsInWindow += 1
            return
        }

        do {
            try await sendPointerMove(dx: dx, dy: dy)
            lastPointerSendUptime = ProcessInfo.processInfo.systemUptime
            pointerSendEventsInWindow += 1
            lastPointerSentDelta = CGPoint(x: dx, y: dy)
            hasFreshPointerInput = false
            if latestPointerInputTimestamp > 0 {
                let delay = max(0, ProcessInfo.processInfo.systemUptime - latestPointerInputTimestamp)
                pointerLatencyTotalInWindow += delay
                pointerLatencySamplesInWindow += 1
            }
        } catch {
            // Pointer movement is best-effort: avoid blocking UI input due to transient socket churn.
            //
            // IMPORTANT:
            // If we keep `hasFreshPointerInput = true` after repeated send failures,
            // the 60Hz pointer loop stays hot on the main actor indefinitely, which can
            // make the entire app feel unresponsive after idle/socket expiry.
            // Drop this frame and allow the loop to idle out; the next real gesture
            // input will immediately restart the loop.
            hasFreshPointerInput = false
            pendingPointerDelta = .zero
            pointerRemainder = .zero
            pointerLogger.debug("Pointer send dropped: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func sendPointerMove(dx: Int, dy: Int) async throws {
        let payload = "type:move\ndx:\(dx)\ndy:\(dy)\n\n"

        do {
            try await ensurePointerSocketConnected()
            try await sendPointerMessage(payload)
        } catch {
            // Pointer socket paths can expire. Re-create once and retry.
            pointerSocketTask?.cancel(with: .goingAway, reason: nil)
            pointerSocketTask = nil
            pointerSocketPath = nil
            pointerSocketOpenedUptime = 0
            try await ensurePointerSocketConnected()
            try await sendPointerMessage(payload)
        }
    }

    /// webOS pointer sockets can silently expire while the control socket stays alive.
    /// Recycle stale pointer sockets before sending so cursor movement remains reliable
    /// after long idle periods without forcing a full TV reconnect.
    private func refreshPointerSocketIfNeeded() {
        guard pointerSocketTask != nil else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let socketAge = pointerSocketOpenedUptime > 0 ? now - pointerSocketOpenedUptime : 0
        let idleFor = lastPointerSendUptime > 0 ? now - lastPointerSendUptime : socketAge

        guard idleFor >= pointerSocketInactivityRefreshInterval || socketAge >= pointerSocketMaxLifetime else {
            return
        }

        pointerLogger.debug(
            "Recycling stale pointer socket idle=\(idleFor, format: .fixed(precision: 1))s age=\(socketAge, format: .fixed(precision: 1))s"
        )
        pointerSocketTask?.cancel(with: .goingAway, reason: nil)
        pointerSocketTask = nil
        pointerSocketPath = nil
        pointerSocketOpenedUptime = 0
    }

    private func maybeLogPointerMetrics() {
        let elapsed = Date().timeIntervalSince(pointerMetricsWindowStartedAt)
        guard elapsed >= pointerMetricsWindow else { return }

        let inputPerSecond = Double(pointerInputEventsInWindow) / elapsed
        let sendPerSecond = Double(pointerSendEventsInWindow) / elapsed
        let averageDelayMs: Double
        if pointerLatencySamplesInWindow > 0 {
            averageDelayMs = (pointerLatencyTotalInWindow / Double(pointerLatencySamplesInWindow)) * 1_000
        } else {
            averageDelayMs = 0
        }

        let storming = inputPerSecond > 240 || sendPerSecond > 90

        let formatted = String(
            format: "Pointer perf input_eps=%.1f send_eps=%.1f avg_delay_ms=%.1f dropped=%d dup=%d",
            inputPerSecond,
            sendPerSecond,
            averageDelayMs,
            pointerDroppedEventsInWindow,
            pointerDuplicateSendsInWindow
        )
        pointerLogger.debug("\(formatted, privacy: .public)")
        if storming {
            pointerLogger.debug("Pointer transport storm warning")
        }

        onPointerMetrics?(
            TVPointerTransportMetrics(
                inputPerSecond: inputPerSecond,
                sendPerSecond: sendPerSecond,
                averageDelayMs: averageDelayMs,
                droppedMoveEvents: pointerDroppedEventsInWindow,
                duplicateMoveEvents: pointerDuplicateSendsInWindow,
                isEventStorming: storming
            )
        )

        pointerMetricsWindowStartedAt = Date()
        pointerInputEventsInWindow = 0
        pointerSendEventsInWindow = 0
        pointerLatencySamplesInWindow = 0
        pointerLatencyTotalInWindow = 0
        pointerDroppedEventsInWindow = 0
        pointerDuplicateSendsInWindow = 0
    }

    private func sendPointerMessageWithReconnect(_ message: String) async throws {
        do {
            try await ensurePointerSocketConnected()
            try await sendPointerMessage(message)
        } catch {
            // Pointer socket endpoints can expire. Recreate once and retry.
            pointerSocketTask?.cancel(with: .goingAway, reason: nil)
            pointerSocketTask = nil
            pointerSocketPath = nil
            pointerSocketOpenedUptime = 0
            try await ensurePointerSocketConnected()
            try await sendPointerMessage(message)
        }
    }

    private func sendPointerMessage(_ message: String) async throws {
        guard let pointerSocketTask else {
            throw LGWebOSSocketError.notConnected
        }
        try await sendTextWithTimeout(
            message,
            over: pointerSocketTask,
            coordinator: pointerSendCoordinator,
            timeout: pointerSendTimeout
        )
    }

    private func sendTextWithTimeout(
        _ text: String,
        over task: URLSessionWebSocketTask,
        coordinator: SocketTextSendCoordinator,
        timeout: TimeInterval
    ) async throws {
        let timeoutNanoseconds = UInt64(max(0.2, timeout) * 1_000_000_000)
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await coordinator.send(text, over: task)
            }
            group.addTask { [weak self] in
                try await Task.sleep(nanoseconds: timeoutNanoseconds)
                await self?.handleSendTimeout(for: task)
                throw LGWebOSSocketError.requestTimedOut
            }

            let first = try await group.next() ?? ()
            _ = first
            group.cancelAll()
        }
    }

    private func handleSendTimeout(for task: URLSessionWebSocketTask) {
        if pointerSocketTask === task {
            pointerLogger.debug("Pointer socket send timeout. Recycling pointer socket.")
            pointerSocketTask?.cancel(with: .goingAway, reason: nil)
            pointerSocketTask = nil
            pointerSocketPath = nil
            pointerSocketOpenedUptime = 0
            lastPointerSendUptime = 0
            return
        }

        guard socketTask === task else { return }
        socketLogger.debug("Control socket send timeout. Recycling control session.")
        // A timed-out control send often indicates a stale socket that no longer drains.
        // Reset the session so the next command path can reconnect instead of hanging.
        onControlSendTimeout?()
        disconnect(emitEvent: false)
    }

    private func startReceiveLoop(for task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task.detached { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    let json = try await Self.JSONCodec.decode(message)
                    await self.processIncoming(json)
                } catch {
                    // Ignore stale receive loops from previously cancelled sockets.
                    let isCurrentTask = await self.isCurrentSocketTask(task)
                    guard isCurrentTask else { return }

                    if Self.isCancellation(error) || Task.isCancelled {
                        await self.disconnect(emitEvent: false)
                    } else {
                        await self.disconnect(emitEvent: true, reason: error.localizedDescription)
                    }
                    return
                }
            }
        }
    }

    nonisolated private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return true
        }

        let text = error.localizedDescription.lowercased()
        return text.contains("cancelled") || text.contains("canceled")
    }

    private func isCurrentSocketTask(_ task: URLSessionWebSocketTask) -> Bool {
        socketTask === task
    }

    private func processIncoming(_ json: JSON) {
        let id = json["id"] as? String
        let type = json["type"] as? String ?? ""

        if id == registerRequestID, type == "response" {
            if let payload = json["payload"] as? JSON,
               let pairingType = payload["pairingType"] as? String,
               pairingType.uppercased() == "PROMPT",
               !hasAnnouncedPairingPrompt {
                hasAnnouncedPairingPrompt = true
                onPairingPrompt?()
            }
        }

        if type == "registered" {
            let payload = json["payload"] as? JSON
            let clientKey = payload?["client-key"] as? String ?? ""
            completeRegistration(with: .success(clientKey))
            return
        }

        if type == "error" {
            let message = errorMessage(from: json)
            if id == registerRequestID {
                completeRegistration(with: .failure(LGWebOSSocketError.registrationFailed(message)))
                return
            }

            if let id {
                completePendingResponse(
                    for: id,
                    with: .failure(LGWebOSSocketError.registrationFailed(message))
                )
            }
            return
        }

        if let id {
            if type == "response", responseIndicatesFailure(json) {
                completePendingResponse(
                    for: id,
                    with: .failure(LGWebOSSocketError.registrationFailed(errorMessage(from: json)))
                )
                return
            }
            completePendingResponse(for: id, with: .success(json))
        }
    }

    private func completePendingResponse(for requestID: String, with result: Result<JSON, Error>) {
        guard var pending = pendingResponses.removeValue(forKey: requestID) else { return }
        pending.timeoutTask?.cancel()
        pending.timeoutTask = nil
        pending.continuation.resume(with: result)
    }

    private func completeRegistration(with result: Result<String, Error>) {
        guard let continuation = registerContinuation else { return }
        registerContinuation = nil
        registerTimeoutTask?.cancel()
        registerTimeoutTask = nil
        continuation.resume(with: result)
    }

    private func handleRegistrationTimeout() {
        guard let pending = registerContinuation else { return }
        registerContinuation = nil
        registerTimeoutTask?.cancel()
        registerTimeoutTask = nil
        pending.resume(throwing: LGWebOSSocketError.requestTimedOut)
    }

    private func errorMessage(from json: JSON) -> String {
        if let direct = json["error"] as? String, !direct.isEmpty {
            return direct
        }

        if let payload = json["payload"] as? JSON {
            let payloadErrorText =
                (payload["errorText"] as? String) ??
                (payload["message"] as? String) ??
                (payload["errorDescription"] as? String) ??
                (payload["reason"] as? String)
            let payloadErrorCode =
                (payload["errorCode"] as? Int) ??
                (payload["errorCode"] as? NSNumber)?.intValue

            if let payloadErrorText, !payloadErrorText.isEmpty, let payloadErrorCode {
                return "\(payloadErrorCode) \(payloadErrorText)"
            }

            if let payloadErrorText, !payloadErrorText.isEmpty {
                return payloadErrorText
            }

            if let payloadErrorCode {
                return "\(payloadErrorCode) unsupported request"
            }
        }

        if let topLevelCode = (json["errorCode"] as? Int) ?? (json["errorCode"] as? NSNumber)?.intValue {
            return "\(topLevelCode) unsupported request"
        }

        return "TV rejected the request."
    }

    private func responseIndicatesFailure(_ json: JSON) -> Bool {
        let payload = json["payload"] as? JSON

        if let topLevelReturn = json["returnValue"] as? Bool, !topLevelReturn {
            return true
        }
        if let payloadReturn = payload?["returnValue"] as? Bool, !payloadReturn {
            return true
        }
        if let payloadError = payload?["errorText"] as? String, !payloadError.isEmpty {
            return true
        }
        if let payloadCode = (payload?["errorCode"] as? Int) ?? (payload?["errorCode"] as? NSNumber)?.intValue,
           payloadCode != 0 {
            return true
        }
        return false
    }

    private func nextRequestID(prefix: String) -> String {
        defer { nextRequestNumber += 1 }
        return "\(prefix)_\(nextRequestNumber)"
    }

    private func normalizedHost(_ rawHost: String) -> String {
        let trimmed = rawHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }

        if let url = URL(string: trimmed), let host = url.host, !host.isEmpty {
            return host
        }

        if let slash = trimmed.firstIndex(of: "/") {
            return String(trimmed[..<slash])
        }

        if let colon = trimmed.lastIndex(of: ":"), !trimmed.contains("]") {
            let maybeHost = String(trimmed[..<colon])
            if !maybeHost.isEmpty {
                return maybeHost
            }
        }

        return trimmed
    }

    private func registerPayload(requestID: String, existingClientKey: String?) -> JSON {
        let permissions = [
            "LAUNCH",
            "LAUNCH_WEBAPP",
            "APP_TO_APP",
            "CONTROL_AUDIO",
            "CONTROL_POWER",
            "READ_RUNNING_APPS",
            "READ_INPUT_DEVICE_LIST",
            "READ_CURRENT_CHANNEL",
            "READ_INSTALLED_APPS",
            "CONTROL_INPUT_JOYSTICK",
            "CONTROL_INPUT_MEDIA_PLAYBACK",
            "CONTROL_INPUT_MEDIA_RECORDING",
            "CONTROL_INPUT_TEXT",
            "CONTROL_MOUSE_AND_KEYBOARD"
        ]

        var payload: JSON = [
            "forcePairing": false,
            "pairingType": "PROMPT",
            "manifest": [
                "manifestVersion": 1,
                "appVersion": "1.0",
                "permissions": permissions,
                // NOTE: webOS accepts an unsigned manifest for local development use.
                // Verify manifest signing requirements for production App Store release.
                "signed": [
                    "appId": "com.reggieboi.pulseremote",
                    "created": "2026-02-14",
                    "localizedAppNames": ["": AppBranding.displayName],
                    "localizedVendorNames": ["": "Pulse Remote"],
                    "permissions": permissions,
                    "serial": "2c2b0baf2cf24dc7916efbf72ecf1775",
                    "vendorId": "com.reggieboi"
                ]
            ]
        ]

        if let existingClientKey, !existingClientKey.isEmpty {
            payload["client-key"] = existingClientKey
        }

        return [
            "id": requestID,
            "type": "register",
            "payload": payload
        ]
    }
}

private final class LGPingCompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var hasCompleted = false

    func tryComplete() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !hasCompleted else { return false }
        hasCompleted = true
        return true
    }
}
