import Foundation

@MainActor
final class ContinueWatchingManager {
    private let defaults: UserDefaults
    private let storageKey: String
    private let maxItems: Int

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = "tvremote.continue_watching.items.v1",
        maxItems: Int = 18
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.maxItems = max(1, maxItems)
    }

    func load() -> [ContinueWatchingItem] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        do {
            let decoded = try JSONDecoder().decode([ContinueWatchingItem].self, from: data)
            return decoded.sorted { $0.capturedAt > $1.capturedAt }
        } catch {
            return []
        }
    }

    @discardableResult
    func clear() -> [ContinueWatchingItem] {
        defaults.removeObject(forKey: storageKey)
        return []
    }

    @discardableResult
    func record(
        nowPlaying: TVNowPlayingState,
        progress: Double? = nil,
        existingItems: [ContinueWatchingItem]
    ) -> [ContinueWatchingItem] {
        let trimmedApp = nowPlaying.appName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedApp.isEmpty else { return existingItems }

        let normalizedTitle = Self.nonEmpty(nowPlaying.title)
        let normalizedSubtitle = Self.nonEmpty(nowPlaying.subtitle)

        var items = existingItems
        let signature = ContinueWatchingItem(
            appName: trimmedApp,
            appID: nowPlaying.appID,
            title: normalizedTitle,
            subtitle: normalizedSubtitle,
            progress: nil
        ).normalizedSignature

        if let index = items.firstIndex(where: { $0.normalizedSignature == signature }) {
            let previous = items[index]
            items.remove(at: index)
            items.insert(
                ContinueWatchingItem(
                    id: previous.id,
                    appName: previous.appName,
                    appID: nowPlaying.appID ?? previous.appID,
                    title: normalizedTitle ?? previous.title,
                    subtitle: normalizedSubtitle ?? previous.subtitle,
                    progress: progress ?? previous.progress,
                    capturedAt: Date()
                ),
                at: 0
            )
        } else {
            items.insert(
                ContinueWatchingItem(
                    appName: trimmedApp,
                    appID: nowPlaying.appID,
                    title: normalizedTitle,
                    subtitle: normalizedSubtitle,
                    progress: progress,
                    capturedAt: Date()
                ),
                at: 0
            )
        }

        if items.count > maxItems {
            items = Array(items.prefix(maxItems))
        }

        persist(items)
        return items
    }

    private func persist(_ items: [ContinueWatchingItem]) {
        do {
            let data = try JSONEncoder().encode(items)
            defaults.set(data, forKey: storageKey)
        } catch {
            // Best-effort persistence.
        }
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
