import Foundation
import Observation
import AppBlockerCore

/// Observable store shared by iOS and macOS settings UI.
@MainActor
@Observable
public final class BlocklistViewModel {
    public private(set) var blocklist: Blocklist
    public private(set) var status: BlockStatus = .noSchedules
    public private(set) var statusHeader: String = "Choose apps or websites to block"
    public var authorizationOK: Bool = true
    /// Extra block targets that live outside the JSON blocklist (e.g. iOS picker web domains).
    public var hasExternalBlockTargets: Bool = false

    private let store: any BlocklistStoring
    private let engine: BlockScheduleEngine
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    public init(
        store: any BlocklistStoring,
        calendar: Calendar = .current
    ) {
        self.store = store
        self.engine = BlockScheduleEngine(calendar: calendar)
        self.blocklist = (try? store.load()) ?? Blocklist()
        refreshStatus()
    }

    public var hasBlockTargets: Bool {
        blocklist.hasBlockTargets || hasExternalBlockTargets
    }

    public func start() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let next = self.engine.nextChange(schedules: self.blocklist.schedules)
                let delay: Duration
                if let next {
                    // Keep both sides Double — Int literals break min/max under Swift 6.
                    let seconds = max(next.timeIntervalSinceNow, 1.0)
                    delay = .seconds(min(seconds, 60.0))
                } else {
                    delay = .seconds(30.0)
                }
                try? await Task.sleep(for: delay)
                self.refreshStatus()
            }
        }
        refreshStatus()
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    public func refreshStatus(now: Date = Date()) {
        let nextStatus = engine.status(schedules: blocklist.schedules, at: now)
        // Only publish when values change — avoids MenuBarExtra / Settings thrash.
        if nextStatus != status {
            status = nextStatus
        }
        let nextHeader: String
        if !authorizationOK {
            nextHeader = "Protection off"
        } else {
            nextHeader = nextStatus.headerText(
                now: now,
                calendar: engine.calendar,
                emptyTargets: !hasBlockTargets
            )
        }
        if nextHeader != statusHeader {
            statusHeader = nextHeader
        }
    }

    public func isBlockedNow(at date: Date = Date()) -> Bool {
        authorizationOK
            && hasBlockTargets
            && engine.isBlocked(schedules: blocklist.schedules, at: date)
    }

    public func updateBlocklist(_ mutate: (inout Blocklist) -> Void) {
        mutate(&blocklist)
        persistAndRefresh()
    }

    public func setApps(tokens: [Data], displayNames: [String]) {
        blocklist.appTokens = tokens
        blocklist.appDisplayNames = displayNames
        persistAndRefresh()
    }

    @discardableResult
    public func addWebsite(_ raw: String) -> Bool {
        var websites = blocklist.websites
        let inserted = BlockedDomain.insert(raw, into: &websites)
        guard inserted else { return false }
        blocklist.websites = websites
        persistAndRefresh()
        return true
    }

    public func removeWebsite(_ domain: String) {
        blocklist.websites.removeAll { $0 == domain }
        persistAndRefresh()
    }

    public func upsertSchedule(_ window: ScheduleWindow) throws {
        if case .failure(let error) = ScheduleValidator.validate(window) {
            throw error
        }
        if let index = blocklist.schedules.firstIndex(where: { $0.id == window.id }) {
            blocklist.schedules[index] = window
        } else {
            blocklist.schedules.append(window)
        }
        persistAndRefresh()
    }

    public func deleteSchedule(id: UUID) {
        blocklist.schedules.removeAll { $0.id == id }
        persistAndRefresh()
    }

    public func setScheduleEnabled(id: UUID, enabled: Bool) {
        guard let index = blocklist.schedules.firstIndex(where: { $0.id == id }) else { return }
        blocklist.schedules[index].isEnabled = enabled
        persistAndRefresh()
    }

    private func persistAndRefresh() {
        do {
            try store.save(blocklist)
        } catch {
            // Local hobby MVP: surface via status header rather than crash.
            statusHeader = "Couldn’t save changes"
            return
        }
        refreshStatus()
    }
}
