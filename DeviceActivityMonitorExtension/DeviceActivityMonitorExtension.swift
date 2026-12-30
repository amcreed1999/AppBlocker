import DeviceActivity
import ManagedSettings
import Foundation
import FamilyControls
import AppBlockerCore

/// Enforces shields while the main app is closed by reacting to DeviceActivity
/// interval and event callbacks.
@objc(AppBlockerMonitor)
final class AppBlockerMonitor: DeviceActivityMonitor {
    private let store = ManagedSettingsStore()
    private let engine = BlockScheduleEngine()

    override func intervalDidStart(for activity: DeviceActivityName) {
        // Snapshot activity name before any work.
        let name = activity.rawValue
        _ = name
        reevaluate()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        let name = activity.rawValue
        _ = name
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
        let blocklist = loadBlocklist()
        let selection = loadSelection()
        let shouldBlock = !blocklist.appTokens.isEmpty
            && engine.isBlocked(schedules: blocklist.schedules)

        if shouldBlock {
            apply(selection: selection)
        } else {
            clear()
        }
    }

    private func apply(selection: FamilyActivitySelection?) {
        guard let selection else {
            clear()
            return
        }
        store.shield.applications = selection.applicationTokens.isEmpty
            ? nil
            : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil
            : .specific(selection.categoryTokens)
    }

    private func clear() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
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
