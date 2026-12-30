import Foundation
import DeviceActivity
import AppBlockerCore

/// Registers one-shot DeviceActivity intervals for focus sessions and breaks.
/// Shared by the iOS app, DeviceActivityMonitor, and ShieldAction extensions.
enum FocusSessionActivityRegistration {
    static func registerSession(
        _ session: FocusSessionSnapshot,
        center: DeviceActivityCenter
    ) throws {
        let plan = DeviceActivityIntervalMath.plan(
            desiredStart: session.startedAt,
            desiredEnd: session.plannedEndAt
        )
        try startMonitoring(
            name: DeviceActivityName(AppConstants.focusSessionActivityName),
            plan: plan,
            center: center,
            replacing: [
                DeviceActivityName(AppConstants.focusSessionActivityName),
                DeviceActivityName(AppConstants.focusBreakActivityName),
            ]
        )
    }

    static func registerBreak(
        endingAt breakEndsAt: Date,
        now: Date = .now,
        center: DeviceActivityCenter
    ) throws {
        let plan = DeviceActivityIntervalMath.planEnding(at: breakEndsAt, now: now)
        let name = DeviceActivityName(AppConstants.focusBreakActivityName)
        try startMonitoring(
            name: name,
            plan: plan,
            center: center,
            replacing: [name]
        )
    }

    static func stopFocusActivities(center: DeviceActivityCenter) {
        center.stopMonitoring([
            DeviceActivityName(AppConstants.focusSessionActivityName),
            DeviceActivityName(AppConstants.focusBreakActivityName),
        ])
    }

    private static func startMonitoring(
        name: DeviceActivityName,
        plan: DeviceActivityIntervalPlan,
        center: DeviceActivityCenter,
        replacing: [DeviceActivityName]
    ) throws {
        if !replacing.isEmpty {
            center.stopMonitoring(replacing)
        }
        let calendar = Calendar.current
        let start = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: plan.scheduledStart
        )
        let end = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: plan.scheduledEnd
        )
        let schedule = DeviceActivitySchedule(
            intervalStart: start,
            intervalEnd: end,
            repeats: false
        )
        do {
            try center.startMonitoring(name, during: schedule)
        } catch {
            throw FocusSessionError.deviceActivityScheduleFailed
        }
    }
}
