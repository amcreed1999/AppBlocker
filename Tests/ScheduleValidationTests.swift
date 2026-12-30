import Testing
import Foundation
@testable import AppBlockerCore

@Suite("Schedule validation")
struct ScheduleValidationTests {
    @Test("Rejects empty weekday selection")
    func emptyWeekdays() {
        let window = ScheduleWindow(
            weekdays: [],
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        #expect(ScheduleValidator.validate(window).error == .emptyWeekdays)
    }

    @Test("Rejects identical start and end")
    func identicalTimes() {
        let window = ScheduleWindow(
            weekdays: [.monday],
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 10, minute: 0)
        )
        #expect(ScheduleValidator.validate(window).error == .identicalStartAndEnd)
    }

    @Test("Accepts overnight windows where end is earlier than start")
    func overnightAccepted() {
        let window = ScheduleWindow(
            weekdays: [.friday],
            start: TimeOfDay(hour: 22, minute: 0),
            end: TimeOfDay(hour: 7, minute: 0)
        )
        #expect(ScheduleValidator.validate(window).error == nil)
        #expect(window.isOvernight)
    }

    @Test("Accepts a normal same-day window")
    func sameDayAccepted() {
        let window = ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        #expect(ScheduleValidator.validate(window).error == nil)
        #expect(!window.isOvernight)
    }
}
