import DeviceActivity
import ManagedSettings
import Foundation
import FamilyControls
import AppBlockerCore

/// Enforces shields while the main app is closed by reacting to DeviceActivity
/// interval and event callbacks — for both recurring schedules and focus sessions.
@objc(AppBlockerMonitor)
final class AppBlockerMonitor: DeviceActivityMonitor {
    private let store = ManagedSettingsStore()
    private let engine = BlockScheduleEngine()
    private let sessionEngine = FocusSessionEngine()

    override func intervalDidStart(for activity: DeviceActivityName) {
        let name = activity.rawValue
        _ = name
        reevaluate()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        let name = activity.rawValue
        if name == AppConstants.focusBreakActivityName {
            // Break ended — resume session shields if the session is still active.
            endBreakIfNeeded()
        }
        if name == AppConstants.focusSessionActivityName {
            completeSessionIfNeeded()
        }
        reevaluate()
    }

    override func eventDidReachThreshold(
        _ event: DeviceActivityEvent.Name,
        activity: DeviceActivityName
    ) {
        let eventName = event.rawValue
        let activityName = activity.rawValue
        _ = (eventName, activityName)
        reevaluate()
    }

    override func intervalWillStartWarning(for activity: DeviceActivityName) {
        reevaluate()
    }

    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        reevaluate()
    }

    private func reevaluate() {
        consumePendingBreakRequest()
        let session = loadAndReconcileSession()
        let selection = loadSelection()
        let blocklist = loadBlocklist()

        if let session, session.isActive {
            if session.shieldsShouldApply {
                apply(selection: selection, typedWebsites: blocklist.websites)
                recordBlockAttemptIfNeeded()
            } else {
                clear()
            }
            return
        }

        let hasApps = !blocklist.appTokens.isEmpty
            || !(selection?.applicationTokens.isEmpty ?? true)
            || !(selection?.categoryTokens.isEmpty ?? true)
        let hasWeb = !blocklist.websites.isEmpty
            || !(selection?.webDomainTokens.isEmpty ?? true)
        let shouldBlock = (hasApps || hasWeb)
            && engine.isBlocked(schedules: blocklist.schedules)

        if shouldBlock {
            apply(selection: selection, typedWebsites: blocklist.websites)
        } else {
            clear()
        }
    }

    private func endBreakIfNeeded() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        let sessionStore = FocusSessionStore(defaults: defaults)
        guard var session = sessionStore.loadActive(), session.phase == .onBreak else { return }
        let now = Date()
        if let updated = try? sessionEngine.apply(.endBreak, to: session, now: now) {
            if updated.isActive {
                sessionStore.replaceActive(updated)
            } else {
                sessionStore.archiveFinished(updated, now: now)
            }
        }
    }

    private func completeSessionIfNeeded() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        let sessionStore = FocusSessionStore(defaults: defaults)
        guard let session = sessionStore.loadActive(), session.isActive else { return }
        let now = Date()
        let reconciled = sessionEngine.reconcile(session, now: now)
        if !reconciled.isActive {
            sessionStore.archiveFinished(reconciled, now: now)
        } else if now >= reconciled.plannedEndAt {
            let finished = sessionEngine.reconcile(reconciled, now: reconciled.plannedEndAt)
            sessionStore.archiveFinished(finished, now: reconciled.plannedEndAt)
        }
    }

    /// Fallback for older builds that only wrote a pending flag. Prefer ShieldAction
    /// starting the break itself (state + schedule + clear shields).
    private func consumePendingBreakRequest() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              defaults.bool(forKey: AppConstants.pendingFocusBreakRequestKey)
        else { return }
        defaults.set(false, forKey: AppConstants.pendingFocusBreakRequestKey)
        let sessionStore = FocusSessionStore(defaults: defaults)
        guard let session = sessionStore.loadActive(), session.isActive else { return }
        let now = Date()
        guard sessionEngine.canStartBreak(session, now: now),
              let updated = try? sessionEngine.apply(.startBreak, to: session, now: now),
              let breakEnd = updated.breakEndsAt
        else { return }

        do {
            try FocusSessionActivityRegistration.registerBreak(
                endingAt: breakEnd,
                now: now,
                center: DeviceActivityCenter()
            )
            sessionStore.replaceActive(updated)
            clear()
        } catch {
            // Leave the focusing session unchanged if scheduling fails.
            _ = error
        }
    }

    private func loadAndReconcileSession() -> FocusSessionSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return nil }
        let sessionStore = FocusSessionStore(defaults: defaults)
        return sessionStore.reconcileAndPersist(now: Date())
    }

    private func recordBlockAttemptIfNeeded() {
        // Best-effort: shield presentations aren't counted precisely from the monitor;
        // the ShieldAction extension increments when the user interacts with a shield.
        _ = ()
    }

    private func apply(selection: FamilyActivitySelection?, typedWebsites: [String]) {
        let applicationTokens = selection?.applicationTokens ?? []
        let categoryTokens = selection?.categoryTokens ?? []
        let webDomainTokens = selection?.webDomainTokens ?? []

        if applicationTokens.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = applicationTokens
        }
        if categoryTokens.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(categoryTokens)
        }
        if webDomainTokens.isEmpty {
            store.shield.webDomains = nil
        } else {
            store.shield.webDomains = webDomainTokens
        }

        let managedDomains = Set(typedWebsites.map { WebDomain(domain: $0) })
        if managedDomains.isEmpty {
            store.webContent.blockedByFilter = nil
        } else {
            store.webContent.blockedByFilter = .specific(managedDomains)
        }
    }

    private func clear() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.webContent.blockedByFilter = nil
        store.clearAllSettings()
    }

    private func loadBlocklist() -> Blocklist {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: AppConstants.blocklistDefaultsKey),
              let decoded = try? JSONDecoder().decode(Blocklist.self, from: data)
        else {
            return Blocklist()
        }
        return decoded
    }

    private func loadSelection() -> FamilyActivitySelection? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: AppConstants.selectionDefaultsKey)
        else {
            return nil
        }
        return try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
    }
}
