import Foundation

/// A one-shot DeviceActivity schedule window after applying Apple's minimum length.
public struct DeviceActivityIntervalPlan: Equatable, Sendable {
    /// Inclusive start components fed to `DeviceActivitySchedule`.
    public var scheduledStart: Date
    /// Exclusive-ish end that should fire `intervalDidEnd`.
    public var scheduledEnd: Date
    /// True when `scheduledStart` was moved earlier than the logical start.
    public var wasPadded: Bool
    /// Seconds added before the logical start (0 when not padded).
    public var paddingSeconds: Int

    public init(
        scheduledStart: Date,
        scheduledEnd: Date,
        wasPadded: Bool,
        paddingSeconds: Int
    ) {
        self.scheduledStart = scheduledStart
        self.scheduledEnd = scheduledEnd
        self.wasPadded = wasPadded
        self.paddingSeconds = paddingSeconds
    }

    public var scheduledDurationSeconds: Int {
        max(0, Int(scheduledEnd.timeIntervalSince(scheduledStart).rounded(.down)))
    }
}

/// Pure helpers for DeviceActivity one-shot intervals.
///
/// `DeviceActivityCenter` rejects schedules shorter than 15 minutes
/// (`MonitoringError.intervalTooShort`). For shorter logical windows we keep the
/// desired *end* and pad `scheduledStart` into the past so `intervalDidEnd`
/// still fires at the right wall-clock moment.
public enum DeviceActivityIntervalMath: Sendable {
    /// Documented / observed minimum length accepted by DeviceActivityCenter.
    public static let minimumIntervalSeconds = 15 * 60

    /// Build a schedule from a desired `[start, end)` window.
    ///
    /// - If `desiredEnd <= desiredStart`, returns a minimum-length plan ending at
    ///   `desiredStart + minimum` (callers should avoid this; treated as invalid input).
    /// - If the window is already long enough, start/end are unchanged.
    /// - Otherwise start is shifted earlier so `end - start == minimumIntervalSeconds`
    ///   while `scheduledEnd` stays at `desiredEnd`.
    public static func plan(
        desiredStart: Date,
        desiredEnd: Date,
        minimumIntervalSeconds: Int = minimumIntervalSeconds
    ) -> DeviceActivityIntervalPlan {
        let minimum = TimeInterval(max(1, minimumIntervalSeconds))

        if desiredEnd <= desiredStart {
            let end = desiredStart.addingTimeInterval(minimum)
            return DeviceActivityIntervalPlan(
                scheduledStart: desiredStart,
                scheduledEnd: end,
                wasPadded: true,
                paddingSeconds: minimumIntervalSeconds
            )
        }

        let duration = desiredEnd.timeIntervalSince(desiredStart)
        if duration + 0.000_1 >= minimum {
            return DeviceActivityIntervalPlan(
                scheduledStart: desiredStart,
                scheduledEnd: desiredEnd,
                wasPadded: false,
                paddingSeconds: 0
            )
        }

        let scheduledStart = desiredEnd.addingTimeInterval(-minimum)
        let padding = Int((minimum - duration).rounded(.up))
        return DeviceActivityIntervalPlan(
            scheduledStart: scheduledStart,
            scheduledEnd: desiredEnd,
            wasPadded: true,
            paddingSeconds: max(0, padding)
        )
    }

    /// Convenience: interval that should end at `desiredEnd`, starting from `now`.
    public static func planEnding(
        at desiredEnd: Date,
        now: Date = .now,
        minimumIntervalSeconds: Int = minimumIntervalSeconds
    ) -> DeviceActivityIntervalPlan {
        plan(
            desiredStart: now,
            desiredEnd: desiredEnd,
            minimumIntervalSeconds: minimumIntervalSeconds
        )
    }

    /// Convenience: interval lasting `durationSeconds` from `now` (end = now + duration).
    public static func plan(
        lasting durationSeconds: Int,
        now: Date = .now,
        minimumIntervalSeconds: Int = minimumIntervalSeconds
    ) -> DeviceActivityIntervalPlan {
        let end = now.addingTimeInterval(TimeInterval(max(0, durationSeconds)))
        return plan(
            desiredStart: now,
            desiredEnd: end,
            minimumIntervalSeconds: minimumIntervalSeconds
        )
    }
}
