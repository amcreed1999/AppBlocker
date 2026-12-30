import ManagedSettings
import Foundation
import AppBlockerCore

/// Handles taps on shield buttons. Can only return limited responses
/// (`.close` / `.defer` / `.none`); break requests are written to the App Group
/// for the main app / DeviceActivityMonitor to apply.
@objc(AppBlockerShieldAction)
final class AppBlockerShieldAction: ShieldActionDelegate {
    private let engine = FocusSessionEngine()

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
            requestBreak()
            // Defer keeps the system from immediately re-showing; monitor clears shields.
            completionHandler(.defer)
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    private func requestBreak() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        let store = FocusSessionStore(defaults: defaults)
        guard let session = store.reconcileAndPersist(now: Date()),
              engine.canStartBreak(session, now: Date())
        else { return }
        defaults.set(true, forKey: AppConstants.pendingFocusBreakRequestKey)
        defaults.set(Date().timeIntervalSince1970, forKey: AppConstants.focusSessionUpdatedAtKey)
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
