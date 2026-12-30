import Foundation
import DeviceActivity
import ManagedSettings
import FamilyControls
import AppBlockerCore

/// Owns focus-session persistence, DeviceActivity registration, and shield apply/clear
/// for timed sessions (in addition to recurring schedule windows).
@MainActor
final class FocusSessionController {
    static let shared = FocusSessionController()

    private let engine = FocusSessionEngine()
    private let store: FocusSessionStore
    private let settingsStore = ManagedSettingsStore()
    private let activityCenter = DeviceActivityCenter()

    private(set) var activeSession: FocusSessionSnapshot?

    init(store: FocusSessionStore? = nil) {
        if let store {
            self.store = store
        } else if let defaults = UserDefaults(suiteName: AppConstants.appGroupID) {
            self.store = FocusSessionStore(defaults: defaults)
        } else {
            self.store = FocusSessionStore(defaults: .standard)
        }
    }

    var history: [SessionHistoryEntry] {
        store.loadHistory()
    }

    @discardableResult
    func refresh(now: Date = .now) -> FocusSessionSnapshot? {
        consumePendingBreakRequest(now: now)
        activeSession = store.reconcileAndPersist(now: now)
        return activeSession
    }

    func start(
        config: FocusSessionConfig,
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date = .now
    ) throws {
        if let existing = refresh(now: now), existing.isActive {
            throw FocusSessionError.sessionAlreadyActive
        }
        let session = try engine.start(config: config, now: now)
        store.replaceActive(session)
        activeSession = session
        try registerSessionMonitoring(session)
        applySessionShields(
            session: session,
            selection: selection,
            typedWebsites: typedWebsites
        )
        FocusHaptics.sessionStarted()
    }

    func takeBreak(
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date = .now
    ) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.startBreak, to: session, now: now)
        persist(session, selection: selection, typedWebsites: typedWebsites)
        try registerBreakMonitoring(session)
        FocusHaptics.breakStarted()
    }

    func endFlexible(
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date = .now
    ) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.endFlexible, to: session, now: now)
        finish(session, selection: selection, typedWebsites: typedWebsites, now: now)
    }

    func beginDeliberateWait(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.beginEarlyEndWait, to: session, now: now)
        store.replaceActive(session)
        activeSession = session
    }

    func cancelDeliberateWait(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.cancelEarlyEndWait, to: session, now: now)
        store.replaceActive(session)
        activeSession = session
    }

    func confirmDeliberate(
        phrase: String,
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date = .now
    ) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.confirmEarlyEnd(phrase: phrase), to: session, now: now)
        finish(session, selection: selection, typedWebsites: typedWebsites, now: now)
    }

    func recordBlockAttempt(now: Date = .now) {
        guard var session = refresh(now: now) else { return }
        if let updated = try? engine.apply(.recordBlockAttempt, to: session, now: now) {
            store.replaceActive(updated)
            activeSession = updated
        }
    }

    /// Re-apply or clear session shields after schedule enforcement runs.
    func syncShields(
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date = .now
    ) {
        guard let session = refresh(now: now) else { return }
        applySessionShields(session: session, selection: selection, typedWebsites: typedWebsites)
    }

    // MARK: - Private

    private func persist(
        _ session: FocusSessionSnapshot,
        selection: FamilyActivitySelection,
        typedWebsites: [String]
    ) {
        if session.isActive {
            store.replaceActive(session)
            activeSession = session
            applySessionShields(session: session, selection: selection, typedWebsites: typedWebsites)
        } else {
            finish(session, selection: selection, typedWebsites: typedWebsites, now: session.endedAt ?? .now)
        }
    }

    private func finish(
        _ session: FocusSessionSnapshot,
        selection: FamilyActivitySelection,
        typedWebsites: [String],
        now: Date
    ) {
        store.archiveFinished(session, now: now)
        activeSession = nil
        stopSessionMonitoring()
        // Leave schedule-based shields to AppModel.applyEnforcement.
        FocusHaptics.sessionEnded()
        _ = (selection, typedWebsites)
    }

    private func applySessionShields(
        session: FocusSessionSnapshot,
        selection: FamilyActivitySelection,
        typedWebsites: [String]
    ) {
        guard session.shieldsShouldApply else {
            // Break: lift shields for the session; schedule may re-apply via AppModel.
            settingsStore.shield.applications = nil
            settingsStore.shield.applicationCategories = nil
            settingsStore.shield.webDomains = nil
            settingsStore.webContent.blockedByFilter = nil
            settingsStore.clearAllSettings()
            return
        }

        let applicationTokens = selection.applicationTokens
        let categoryTokens = selection.categoryTokens
        let webDomainTokens = selection.webDomainTokens

        settingsStore.shield.applications = applicationTokens.isEmpty ? nil : applicationTokens
        if categoryTokens.isEmpty {
            settingsStore.shield.applicationCategories = nil
        } else {
            settingsStore.shield.applicationCategories = .specific(categoryTokens)
        }
        settingsStore.shield.webDomains = webDomainTokens.isEmpty ? nil : webDomainTokens

        let managedDomains = Set(typedWebsites.map { WebDomain(domain: $0) })
        settingsStore.webContent.blockedByFilter = managedDomains.isEmpty ? nil : .specific(managedDomains)
    }

    private func registerSessionMonitoring(_ session: FocusSessionSnapshot) throws {
        stopSessionMonitoring()
        let calendar = Calendar.current
        let start = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: session.startedAt
        )
        let end = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: session.plannedEndAt
        )
        let schedule = DeviceActivitySchedule(
            intervalStart: start,
            intervalEnd: end,
            repeats: false
        )
        try activityCenter.startMonitoring(
            DeviceActivityName(AppConstants.focusSessionActivityName),
            during: schedule
        )
    }

    private func registerBreakMonitoring(_ session: FocusSessionSnapshot) throws {
        guard let breakEnd = session.breakEndsAt else { return }
        let calendar = Calendar.current
        let start = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: Date()
        )
        let end = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: breakEnd
        )
        let schedule = DeviceActivitySchedule(
            intervalStart: start,
            intervalEnd: end,
            repeats: false
        )
        // Stop previous break activity if any, then start a new one.
        let breakName = DeviceActivityName(AppConstants.focusBreakActivityName)
        activityCenter.stopMonitoring([breakName])
        try activityCenter.startMonitoring(breakName, during: schedule)
    }

    private func stopSessionMonitoring() {
        let names = [
            DeviceActivityName(AppConstants.focusSessionActivityName),
            DeviceActivityName(AppConstants.focusBreakActivityName),
        ]
        activityCenter.stopMonitoring(names)
    }

    private func consumePendingBreakRequest(now: Date) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              defaults.bool(forKey: AppConstants.pendingFocusBreakRequestKey)
        else { return }
        defaults.set(false, forKey: AppConstants.pendingFocusBreakRequestKey)
        guard var session = store.loadActive(), session.isActive else { return }
        if let updated = try? engine.apply(.startBreak, to: session, now: now) {
            store.replaceActive(updated)
            activeSession = updated
            try? registerBreakMonitoring(updated)
            // Shields cleared on next syncShields / apply.
            FocusHaptics.breakStarted()
        }
    }
}
