import Testing
import Foundation
@testable import AppBlockerCore

@Suite("DST and calendar edge cases")
struct DSTAndCalendarTests {
    @Test("Spring-forward morning window still uses wall-clock hours")
    func springForwardWallClock() throws {
        // US Eastern: 2026-03-08 springs forward (2:00 → 3:00).
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let engine = BlockScheduleEngine(calendar: cal)

        let morning = ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )

        // Monday 9 March 2026 is after the transition; 10:00–12:00 local still applies.
        let at1100 = cal.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 11, minute: 0))!
        let at1200 = cal.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 12, minute: 0))!
        #expect(engine.isBlocked(schedules: [morning], at: at1100))
        #expect(!engine.isBlocked(schedules: [morning], at: at1200))
    }

    @Test("Fall-back overnight window spans the repeated hour without ending early")
    func fallBackOvernight() throws {
        // US Eastern: 2026-11-01 falls back (2:00 → 1:00).
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let engine = BlockScheduleEngine(calendar: cal)

        // Saturday night into Sunday morning around the transition.
        let overnight = ScheduleWindow(
            weekdays: [.saturday],
            start: TimeOfDay(hour: 22, minute: 0),
            end: TimeOfDay(hour: 7, minute: 0)
        )

        let sat2300 = cal.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 23, minute: 0))!
        let sun0600 = cal.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 6, minute: 0))!
        let sun0700 = cal.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 7, minute: 0))!

        #expect(engine.isBlocked(schedules: [overnight], at: sat2300))
        #expect(engine.isBlocked(schedules: [overnight], at: sun0600))
        #expect(!engine.isBlocked(schedules: [overnight], at: sun0700))
    }

    @Test("Clock jump forward out of a window opens access on re-evaluation")
    func clockJumpOutOfWindow() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let engine = BlockScheduleEngine(calendar: cal)

        let morning = ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )

        let before = cal.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 11, minute: 0))!
        let afterJump = cal.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 13, minute: 0))!
        #expect(engine.isBlocked(schedules: [morning], at: before))
        #expect(!engine.isBlocked(schedules: [morning], at: afterJump))
    }
}
