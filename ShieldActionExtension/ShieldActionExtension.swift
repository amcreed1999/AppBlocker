import ManagedSettings
import DeviceActivity
import Foundation
import AppBlockerCore

/// Handles taps on shield buttons. Can only return limited responses
/// (`.close` / `.defer` / `.none`).
///
/// Primary button starts a break immediately: updates App Group session state,
/// clears ManagedSettings shields, and registers a (padded) DeviceActivity
/// interval so `intervalDidEnd` re-applies blocks when the break finishes.
@objc(AppBlockerShieldAction)
final class AppBlockerShieldAction: ShieldActionDelegate {
    private let engine = FocusSessionEngine()
    private let settingsStore = ManagedSettingsStore()
    private let activityCenter = DeviceActivityCenter()

    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handle(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handle(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handle(action: action, completionHandler: completionHandler)
    }

    private func handle(
        action: ShieldAction,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        incrementBlockAttempt()

        switch action {
        case .primaryButtonPressed:
            let started = startBreakNow()
            // `.defer` avoids an immediate re-shield while we clear settings.
            completionHandler(started ? .defer : .close)
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    /// Returns true when a break was successfully started (state + schedule + shields).
    @discardableResult
    private func startBreakNow() -> Bool {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return false }
        let store = FocusSessionStore(defaults: defaults)
        let now = Date()
        guard let session = store.reconcileAndPersist(now: now) else { return false }
        // Locked / exhausted breaks — do not mutate state.
        guard engine.canStartBreak(session, now: now) else { return false }

        guard let next = try? engine.apply(.startBreak, to: session, now: now),
              let breakEnd = next.breakEndsAt
        else { return false }

        // Schedule before persisting so a DeviceActivity rejection cannot
        // consume a break slot without an automatic re-block.
        do {
            try FocusSessionActivityRegistration.registerBreak(
                endingAt: breakEnd,
                now: now,
                center: activityCenter
            )
        } catch {
            return false
        }

        store.replaceActive(next)
        defaults.set(Date().timeIntervalSince1970, forKey: AppConstants.focusSessionUpdatedAtKey)
        // Clear any stale pending flag from older builds.
        defaults.set(false, forKey: AppConstants.pendingFocusBreakRequestKey)

        clearShields()
        return true
    }

    private func clearShields() {
        settingsStore.shield.applications = nil
        settingsStore.shield.applicationCategories = nil
        settingsStore.shield.webDomains = nil
        settingsStore.webContent.blockedByFilter = nil
        settingsStore.clearAllSettings()
    }

    private func incrementBlockAttempt() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        let store = FocusSessionStore(defaults: defaults)
        guard var session = store.loadActive(), session.isActive else { return }
        if let updated = try? engine.apply(.recordBlockAttempt, to: session, now: Date()) {
            store.replaceActive(updated)
        }
    }
}
