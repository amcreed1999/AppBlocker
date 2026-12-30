import Foundation

/// Pure scheduling engine: expand windows, merge, and answer "blocked now?" /
/// "next change" using device-local calendars.
public struct BlockScheduleEngine: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .current) {
        var cal = calendar
        // Scheduling is always in the device's local wall clock.
        if cal.timeZone.identifier.isEmpty {
            cal.timeZone = .current
        }
        self.calendar = cal
    }

    /// Expand enabled windows into absolute half-open intervals covering
    /// `[from - 1 day, from + lookAheadDays]`, then merge overlaps.
    public func mergedIntervals(
        schedules: [ScheduleWindow],
        around from: Date,
        lookAheadDays: Int = 8
    ) -> [ScheduleInterval] {
        let enabled = schedules.filter(\.isEnabled)
        guard !enabled.isEmpty else { return [] }

        let startDay = calendar.startOfDay(for: from)
        guard let rangeStart = calendar.date(byAdding: .day, value: -1, to: startDay),
              let rangeEnd = calendar.date(byAdding: .day, value: lookAheadDays, to: startDay)
        else {
            return []
        }

        var intervals: [ScheduleInterval] = []
        var dayCursor = rangeStart
        while dayCursor < rangeEnd {
            let weekdayIndex = calendar.component(.weekday, from: dayCursor)
            guard let weekday = Weekday(rawValue: weekdayIndex) else {
                dayCursor = calendar.date(byAdding: .day, value: 1, to: dayCursor) ?? rangeEnd
                continue
            }

            for window in enabled {
                intervals.append(contentsOf: expand(window: window, on: dayCursor, weekday: weekday))
            }

            dayCursor = calendar.date(byAdding: .day, value: 1, to: dayCursor) ?? rangeEnd
        }

        return ScheduleMerger.merge(intervals)
    }

    public func status(schedules: [ScheduleWindow], at date: Date = Date()) -> BlockStatus {
        let intervals = mergedIntervals(schedules: schedules, around: date)
        if intervals.isEmpty {
            return .noSchedules
        }

        if let active = intervals.first(where: { $0.contains(date) }) {
            return .blocked(until: active.end)
        }

        if let next = intervals.first(where: { $0.start > date }) {
            return .nextBlock(at: next.start)
        }

        return .noSchedules
    }

    public func isBlocked(schedules: [ScheduleWindow], at date: Date = Date()) -> Bool {
        if case .blocked = status(schedules: schedules, at: date) {
            return true
        }
        return false
    }

    /// Date of the next status change (end of current block or start of next), if any.
    public func nextChange(schedules: [ScheduleWindow], after date: Date = Date()) -> Date? {
        switch status(schedules: schedules, at: date) {
        case .blocked(let until):
            return until
        case .nextBlock(let at):
            return at
        case .noSchedules:
            return nil
        }
    }

    // MARK: - Expansion

    private func expand(
        window: ScheduleWindow,
        on dayStart: Date,
        weekday: Weekday
    ) -> [ScheduleInterval] {
        if window.isOvernight {
            // Overnight windows are anchored on the start weekday.
            guard window.weekdays.contains(weekday) else { return [] }
            guard let start = date(on: dayStart, at: window.start),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart),
                  let end = date(on: nextDay, at: window.end),
                  start < end
            else {
                return []
            }
            return [ScheduleInterval(start: start, end: end)]
        }

        // Same-day window: active on each selected weekday.
        guard window.weekdays.contains(weekday) else { return [] }
        guard let start = date(on: dayStart, at: window.start),
              let end = date(on: dayStart, at: window.end),
              start < end
        else {
            return []
        }
        return [ScheduleInterval(start: start, end: end)]
    }

    private func date(on dayStart: Date, at time: TimeOfDay) -> Date? {
        calendar.date(
            bySettingHour: time.hour,
            minute: time.minute,
            second: 0,
            of: dayStart
        )
    }
}
