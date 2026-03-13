import Foundation

@MainActor
final class WakeDiagnosticsLogger {
    private let retainedEntryLimit: Int
    private var entries: [TVWakeDiagnosticEntry] = []

    init(retainedEntryLimit: Int = 200) {
        self.retainedEntryLimit = retainedEntryLimit
    }

    func record(_ entry: TVWakeDiagnosticEntry) {
        entries.append(entry)
        if entries.count > retainedEntryLimit {
            entries.removeFirst(entries.count - retainedEntryLimit)
        }
    }

    func entries(for deviceID: String) -> [TVWakeDiagnosticEntry] {
        entries.filter { $0.deviceID == deviceID }
    }

    func latestSummary(for deviceID: String) -> String? {
        guard let last = entries.last(where: { $0.deviceID == deviceID }) else { return nil }
        if last.metadata.isEmpty {
            return last.event
        }
        let parts = last.metadata
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        return "\(last.event) \(parts)"
    }
}
