import Foundation

final class ConnectionRecoveryService {
    struct Tuning {
        var initialBackoff: TimeInterval = 0.35
        var multiplier: Double = 1.8
        var maxBackoff: TimeInterval = 5.0
    }

    private let tuning: Tuning
    private(set) var attemptCount = 0

    init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    func reset() {
        attemptCount = 0
    }

    func markAttempt() -> ConnectionRecoveryStatus {
        attemptCount += 1
        return ConnectionRecoveryStatus(
            attemptCount: attemptCount,
            nextRetryDelay: nextBackoffDelay,
            hint: nil
        )
    }

    var nextBackoffDelay: TimeInterval {
        guard attemptCount > 0 else { return 0 }
        let exponent = max(0, attemptCount - 1)
        let delay = tuning.initialBackoff * pow(tuning.multiplier, Double(exponent))
        return min(delay, tuning.maxBackoff)
    }

    func hint(
        for connectionState: TVConnectionState,
        networkReady: Bool
    ) -> String? {
        if !networkReady {
            return "Wi-Fi is unavailable on this iPhone."
        }

        switch connectionState {
        case .pairing:
            return "Approve pairing on your TV screen."
        case .reconnecting:
            return "Pulse is restoring the socket session."
        case let .failed(message):
            return message
        case .idle, .scanning, .discovered, .connected:
            return nil
        }
    }
}
