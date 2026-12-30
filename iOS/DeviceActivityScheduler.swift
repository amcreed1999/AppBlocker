import Foundation
import DeviceActivity
import AppBlockerCore

/// Registers one repeating DeviceActivity schedule per enabled window so the
/// monitor extension can apply/clear ManagedSettings while the app is closed.
///
/// `@MainActor` because `DeviceActivityCenter` is not Sendable and is used from
/// the main-actor `AppModel`.
@MainActor
final class DeviceActivityScheduler {
    static let shared = DeviceActivityScheduler()

    func reschedule(
        windows: [ScheduleWindow],
        center: DeviceActivityCenter,
        preservingFocusActivities: Bool = false
    ) throws {
        let focusNames: Set<String> = [
            AppConstants.focusSessionActivityName,
            AppConstants.focusBreakActivityName,
        ]
        let previous = center.activities.filter { activity in
            if preservingFocusActivities, focusNames.contains(activity.rawValue) {
                return false
            }
            return true
        }
        if !previous.isEmpty {
            center.stopMonitoring(previous)
        }

        let enabled = windows.filter(\.isEnabled)
        guard !enabled.isEmpty else { return }

        for window in enabled {
            let name = DeviceActivityName("window.\(window.id.uuidString)")
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(
                    hour: window.start.hour,
                    minute: window.start.minute,
                    second: 0
                ),
                intervalEnd: DateComponents(
                    hour: window.end.hour,
                    minute: window.end.minute,
                    second: 0
                ),
                repeats: true
            )
            // DeviceActivity schedules are daily templates. Weekday filtering is
            // enforced again inside the monitor via AppBlockerCore so overnight
            // and multi-day selections stay correct even if the system fires daily.
            try center.startMonitoring(name, during: schedule)
        }
    }
}
