import Testing
import Foundation
@testable import AppBlockerCore

@Suite("Block schedule engine")
struct BlockScheduleEngineTests {
    /// Fixed UTC calendar so wall-clock assertions are stable on Linux CI.
    private let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.locale = Locale(identifier: "en_US_POSIX")
        return cal
    }()

    private var engine: BlockScheduleEngine {
        BlockScheduleEngine(calendar: calendar)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // Monday 2 March 2026 … Friday 6 March 2026 are Mon–Fri.

    @Test("Morning weekday window blocks at start and frees at exclusive end")
    func morningWindowBounds() {
        let morning = ScheduleWindow(
            name: "Morning",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )

        #expect(engine.isBlocked(schedules: [morning], at: date(2026, 3, 2, 10, 0)))
        #expect(engine.isBlocked(schedules: [morning], at: date(2026, 3, 2, 11, 59)))
        #expect(!engine.isBlocked(schedules: [morning], at: date(2026, 3, 2, 12, 0)))
        #expect(!engine.isBlocked(schedules: [morning], at: date(2026, 3, 2, 9, 59)))
        #expect(!engine.isBlocked(schedules: [morning], at: date(2026, 3, 1, 11, 0))) // Sunday
    }

    @Test("Overlapping windows never create a gap — blocked until latest end")
    func overlappingNoGap() {
        let morning = ScheduleWindow(
            name: "Morning",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        let overlap = ScheduleWindow(
            name: "Overlap",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 11, minute: 30),
            end: TimeOfDay(hour: 13, minute: 0)
        )

        let noon = date(2026, 3, 2, 12, 0)
        #expect(engine.isBlocked(schedules: [morning, overlap], at: noon))

        let status = engine.status(schedules: [morning, overlap], at: date(2026, 3, 2, 11, 0))
        guard case .blocked(let until) = status else {
            Issue.record("Expected blocked status")
            return
        }
        #expect(until == date(2026, 3, 2, 13, 0))
    }

    @Test("Afternoon window starts without another tap after morning ends")
    func twoWindowsSameDay() {
        let morning = ScheduleWindow(
            name: "Morning",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        let afternoon = ScheduleWindow(
            name: "Afternoon",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 14, minute: 0),
            end: TimeOfDay(hour: 15, minute: 30)
        )
        let schedules = [morning, afternoon]

        #expect(engine.isBlocked(schedules: schedules, at: date(2026, 3, 2, 10, 30)))
        #expect(!engine.isBlocked(schedules: schedules, at: date(2026, 3, 2, 12, 30)))
        #expect(engine.isBlocked(schedules: schedules, at: date(2026, 3, 2, 14, 0)))
        #expect(!engine.isBlocked(schedules: schedules, at: date(2026, 3, 2, 15, 30)))

        let between = engine.status(schedules: schedules, at: date(2026, 3, 2, 13, 0))
        guard case .nextBlock(let at) = between else {
            Issue.record("Expected next block at 14:00")
            return
        }
        #expect(at == date(2026, 3, 2, 14, 0))
    }

    @Test("Overnight Friday 22:00–07:00 ends Saturday morning")
    func overnightFriday() {
        let overnight = ScheduleWindow(
            name: "Night",
            weekdays: [.friday],
            start: TimeOfDay(hour: 22, minute: 0),
            end: TimeOfDay(hour: 7, minute: 0)
        )

        // Friday 6 March 2026
        #expect(!engine.isBlocked(schedules: [overnight], at: date(2026, 3, 6, 21, 59)))
        #expect(engine.isBlocked(schedules: [overnight], at: date(2026, 3, 6, 22, 0)))
        #expect(engine.isBlocked(schedules: [overnight], at: date(2026, 3, 6, 23, 30)))
        // Saturday morning
        #expect(engine.isBlocked(schedules: [overnight], at: date(2026, 3, 7, 6, 59)))
        #expect(!engine.isBlocked(schedules: [overnight], at: date(2026, 3, 7, 7, 0)))
        // Thursday night should not match a Friday-only overnight
        #expect(!engine.isBlocked(schedules: [overnight], at: date(2026, 3, 5, 23, 0)))
    }

    @Test("Disabling one window restores access only if no other window is active")
    func disableWhileAnotherActive() {
        let morning = ScheduleWindow(
            name: "Morning",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0),
            isEnabled: true
        )
        var overlap = ScheduleWindow(
            name: "Overlap",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 11, minute: 30),
            end: TimeOfDay(hour: 13, minute: 0),
            isEnabled: true
        )

        let duringBoth = date(2026, 3, 2, 11, 45)
        #expect(engine.isBlocked(schedules: [morning, overlap], at: duringBoth))

        overlap.isEnabled = false
        #expect(engine.isBlocked(schedules: [morning, overlap], at: duringBoth))

        var morningOff = morning
        morningOff.isEnabled = false
        #expect(!engine.isBlocked(schedules: [morningOff, overlap], at: duringBoth))
    }

    @Test("Disabling the last active schedule restores access immediately")
    func disableLastActive() {
        var morning = ScheduleWindow(
            name: "Morning",
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        let now = date(2026, 3, 2, 11, 0)
        #expect(engine.isBlocked(schedules: [morning], at: now))
        morning.isEnabled = false
        #expect(!engine.isBlocked(schedules: [morning], at: now))
        #expect(engine.status(schedules: [morning], at: now) == .noSchedules)
    }

    @Test("Status header copy for blocked and next block")
    func statusHeaderCopy() {
        let morning = ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )

        let blocked = engine.status(schedules: [morning], at: date(2026, 3, 2, 11, 0))
        #expect(
            blocked.headerText(now: date(2026, 3, 2, 11, 0), calendar: calendar, emptyTargets: false)
                == "Blocked until 12:00"
        )

        let next = engine.status(schedules: [morning], at: date(2026, 3, 2, 9, 0))
        #expect(
            next.headerText(now: date(2026, 3, 2, 9, 0), calendar: calendar, emptyTargets: false)
                == "Next block today at 10:00"
        )

        let sunday = engine.status(schedules: [morning], at: date(2026, 3, 1, 9, 0))
        #expect(
            sunday.headerText(now: date(2026, 3, 1, 9, 0), calendar: calendar, emptyTargets: false)
                == "Next block Monday at 10:00"
        )

        #expect(
            blocked.headerText(now: date(2026, 3, 2, 11, 0), calendar: calendar, emptyTargets: true)
                == "Choose apps or websites to block"
        )

        #expect(
            BlockStatus.noSchedules.headerText(
                now: date(2026, 3, 2, 11, 0),
                calendar: calendar,
                emptyTargets: false
            ) == "Add a schedule to start blocking"
        )
    }

    @Test("Wake after overnight end leaves access open")
    func wakeAfterWindowEnd() {
        let overnight = ScheduleWindow(
            weekdays: [.friday],
            start: TimeOfDay(hour: 22, minute: 0),
            end: TimeOfDay(hour: 7, minute: 0)
        )
        // Simulate Mac waking Saturday at 8:00 after the window ended at 7:00
        #expect(!engine.isBlocked(schedules: [overnight], at: date(2026, 3, 7, 8, 0)))
    }

    @Test("Next change after wake mid-block is the merged end")
    func nextChangeWhileBlocked() {
        let morning = ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        let change = engine.nextChange(schedules: [morning], after: date(2026, 3, 2, 11, 0))
        #expect(change == date(2026, 3, 2, 12, 0))
    }
}
