import Foundation
import Combine

#if canImport(WatchConnectivity)
import WatchConnectivity

@MainActor
final class WatchConnectivityManager: NSObject, ObservableObject {
    @Published private(set) var isReachable = false

    private let session: WCSession?

    override init() {
        session = WCSession.isSupported() ? WCSession.default : nil
        super.init()
        session?.delegate = self
        session?.activate()
        isReachable = session?.isReachable ?? false
    }

    func sendContext(_ payload: [String: Any]) {
        guard let session else { return }
        do {
            try session.updateApplicationContext(payload)
        } catch {
            // Best-effort update.
        }
    }

    func sendMessage(_ payload: [String: Any]) {
        guard let session, session.isReachable else { return }
        session.sendMessage(payload, replyHandler: nil) { _ in }
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor [weak self] in
            self?.isReachable = session.isReachable
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor [weak self] in
            self?.isReachable = session.isReachable
        }
    }

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}

#else

@MainActor
final class WatchConnectivityManager: ObservableObject {
    @Published private(set) var isReachable = false

    func sendContext(_ payload: [String: Any]) {
        _ = payload
    }

    func sendMessage(_ payload: [String: Any]) {
        _ = payload
    }
}

#endif
