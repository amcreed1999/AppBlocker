import Foundation
import Observation
import AppBlockerCore

/// Observable store shared by iOS and macOS settings UI.
@MainActor
@Observable
public final class BlocklistViewModel {
    public private(set) var blocklist: Blocklist
    public private(set) var status: BlockStatus = .noSchedules
    public private(set) var statusHeader: String = "Choose apps to block"
    public var authorizationOK: Bool = true

    private let store: any BlocklistStoring
    private let engine: BlockScheduleEngine
    private var refreshTask: Task<Void, Never>?

    public init(
        store: any BlocklistStoring,
        calendar: Calendar = .current
    ) {
        self.store = store
        self.engine = BlockScheduleEngine(calendar: calendar)
        self.blocklist = (try? store.load()) ?? Blocklist()
        refreshStatus()
    }

    public func start() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                let next: Date? = await MainActor.run {
                    guard let self else { return nil }
                    return self.engine.nextChange(schedules: self.blocklist.schedules)
                }
                let delay: Duration
                if let next {
                    let seconds = max(next.timeIntervalSinceNow, 1)
                    delay = .seconds(min(seconds, 60))
                } else {
                    delay = .seconds(30)
                }
                try? await Task.sleep(for: delay)
                await MainActor.run { self?.refreshStatus() }
            }
        }
        refreshStatus()
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    public func refreshStatus(now: Date = Date()) {
        status = engine.status(schedules: blocklist.schedules, at: now)
        if !authorizationOK {
            statusHeader = "Protection off"
        } else {
            statusHeader = status.headerText(
                now: now,
                calendar: engine.calendar,
                emptyApps: !blocklist.hasSelectedApps
            )
        }
    }

    public func isBlockedNow(at date: Date = Date()) -> Bool {
        authorizationOK
            && blocklist.hasSelectedApps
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
