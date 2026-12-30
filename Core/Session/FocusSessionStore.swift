import Foundation

/// Persists the active focus session and session history in the App Group.
public final class FocusSessionStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let engine = FocusSessionEngine()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
    }

    public convenience init(suiteName: String) {
        self.init(defaults: UserDefaults(suiteName: suiteName) ?? .standard)
    }

    // MARK: - Active session

    public func loadActive() -> FocusSessionSnapshot? {
        guard let data = defaults.data(forKey: AppConstants.activeFocusSessionKey) else { return nil }
        return try? decoder.decode(FocusSessionSnapshot.self, from: data)
    }

    public func saveActive(_ session: FocusSessionSnapshot?) {
        if let session {
            if let data = try? encoder.encode(session) {
                defaults.set(data, forKey: AppConstants.activeFocusSessionKey)
            }
        } else {
            defaults.removeObject(forKey: AppConstants.activeFocusSessionKey)
        }
        defaults.set(Date().timeIntervalSince1970, forKey: AppConstants.focusSessionUpdatedAtKey)
    }

    /// Load, reconcile with `now`, persist if phase changed, and archive when finished.
    @discardableResult
    public func reconcileAndPersist(now: Date = .now) -> FocusSessionSnapshot? {
        guard var session = loadActive() else { return nil }
        let reconciled = engine.reconcile(session, now: now)
        if reconciled != session {
            session = reconciled
            if session.isActive {
                saveActive(session)
            } else {
                archiveFinished(session, now: now)
            }
        }
        return session.isActive ? session : nil
    }

    public func replaceActive(_ session: FocusSessionSnapshot) {
        saveActive(session)
    }

    public func clearActive() {
        saveActive(nil)
    }

    public func archiveFinished(_ session: FocusSessionSnapshot, now: Date = .now) {
        let entry = SessionHistoryEntry(from: session, engine: engine, now: now)
        appendHistory(entry)
        clearActive()
    }

    // MARK: - History

    public func loadHistory() -> [SessionHistoryEntry] {
        guard let data = defaults.data(forKey: AppConstants.sessionHistoryKey) else { return [] }
        return (try? decoder.decode([SessionHistoryEntry].self, from: data)) ?? []
    }

    public func appendHistory(_ entry: SessionHistoryEntry) {
        var items = loadHistory()
        items.insert(entry, at: 0)
        // Soft cap keeps App Group small; Phase 2 can export before pruning.
        if items.count > 500 {
            items = Array(items.prefix(500))
        }
        if let data = try? encoder.encode(items) {
            defaults.set(data, forKey: AppConstants.sessionHistoryKey)
        }
    }

    public func replaceHistory(_ entries: [SessionHistoryEntry]) {
        if let data = try? encoder.encode(entries) {
            defaults.set(data, forKey: AppConstants.sessionHistoryKey)
        }
    }
}
