import Foundation
import Network

protocol DeviceReachabilityProbing: AnyObject {
    func isReachable(profile: TVWakeProfile) async -> Bool
}

final class DeviceReachabilityProbe: DeviceReachabilityProbing {
    private let timeout: TimeInterval

    init(timeout: TimeInterval = 0.4) {
        self.timeout = timeout
    }

    func isReachable(profile: TVWakeProfile) async -> Bool {
        guard let host = profile.lastKnownIP?.trimmingCharacters(in: .whitespacesAndNewlines),
              !host.isEmpty else {
            return false
        }

        for port in [3000, 3001] {
            if await probeTCP(host: host, port: UInt16(port), timeout: timeout) {
                return true
            }
        }

        return false
    }

    private func probeTCP(host: String, port: UInt16, timeout: TimeInterval) async -> Bool {
        await withCheckedContinuation { continuation in
            guard let nwPort = NWEndpoint.Port(rawValue: port) else {
                continuation.resume(returning: false)
                return
            }

            let connection = NWConnection(
                host: NWEndpoint.Host(host),
                port: nwPort,
                using: .tcp
            )
            let queue = DispatchQueue(label: "com.reggieboi.tvremote.wake.probe.\(host).\(port)")
            let completionGate = WakeProbeCompletionGate()
            let finish: @Sendable (Bool) -> Void = { success in
                guard completionGate.tryComplete() else { return }
                connection.stateUpdateHandler = nil
                connection.cancel()
                continuation.resume(returning: success)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    finish(true)
                case .failed, .cancelled:
                    finish(false)
                default:
                    break
                }
            }
            connection.start(queue: queue)

            queue.asyncAfter(deadline: .now() + timeout) {
                finish(false)
            }
        }
    }
}

private final class WakeProbeCompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private nonisolated(unsafe) var completed = false

    nonisolated func tryComplete() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return false }
        completed = true
        return true
    }
}
