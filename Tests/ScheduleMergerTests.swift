import Testing
import Foundation
@testable import AppBlockerCore

@Suite("Schedule interval merging")
struct ScheduleMergerTests {
    private let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @Test("Overlapping windows merge with no gap")
    func overlappingMerge() {
        // Spec example: window ending at noon + 11:30–13:00 → blocked until 13:00
        let a = ScheduleInterval(start: date(2026, 3, 2, 10, 0), end: date(2026, 3, 2, 12, 0))
        let b = ScheduleInterval(start: date(2026, 3, 2, 11, 30), end: date(2026, 3, 2, 13, 0))
        let merged = ScheduleMerger.merge([a, b])
        #expect(merged.count == 1)
        #expect(merged[0].start == date(2026, 3, 2, 10, 0))
        #expect(merged[0].end == date(2026, 3, 2, 13, 0))
    }

    @Test("Back-to-back windows merge (end equals next start)")
    func backToBackMerge() {
        let a = ScheduleInterval(start: date(2026, 3, 2, 10, 0), end: date(2026, 3, 2, 12, 0))
        let b = ScheduleInterval(start: date(2026, 3, 2, 12, 0), end: date(2026, 3, 2, 13, 0))
        let merged = ScheduleMerger.merge([a, b])
        #expect(merged.count == 1)
        #expect(merged[0].end == date(2026, 3, 2, 13, 0))
    }

    @Test("Gapped windows stay separate")
    func gappedStaySeparate() {
        let a = ScheduleInterval(start: date(2026, 3, 2, 10, 0), end: date(2026, 3, 2, 12, 0))
        let b = ScheduleInterval(start: date(2026, 3, 2, 14, 0), end: date(2026, 3, 2, 15, 30))
        let merged = ScheduleMerger.merge([a, b])
        #expect(merged.count == 2)
    }

    @Test("Contains is start-inclusive and end-exclusive")
    func halfOpenContains() {
        let interval = ScheduleInterval(start: date(2026, 3, 2, 10, 0), end: date(2026, 3, 2, 12, 0))
        #expect(interval.contains(date(2026, 3, 2, 10, 0)))
        #expect(interval.contains(date(2026, 3, 2, 11, 59)))
        #expect(!interval.contains(date(2026, 3, 2, 12, 0)))
        #expect(!interval.contains(date(2026, 3, 2, 9, 59)))
    }
}
