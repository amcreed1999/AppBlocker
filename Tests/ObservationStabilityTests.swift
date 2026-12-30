import Foundation
import Testing
@testable import AppBlockerCore

@Suite("Status refresh stability helpers")
struct ObservationStabilityTests {
    @Test("BlockStatus equality holds across identical cases")
    func statusEquality() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(BlockStatus.blocked(until: date) == BlockStatus.blocked(until: date))
        #expect(BlockStatus.nextBlock(at: date) == BlockStatus.nextBlock(at: date))
        #expect(BlockStatus.noSchedules == BlockStatus.noSchedules)
        #expect(BlockStatus.blocked(until: date) != BlockStatus.noSchedules)
    }

    @Test("Header copy is stable for the same inputs")
    func headerStability() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let a = BlockStatus.blocked(until: date).headerText(
            now: date,
            calendar: calendar,
            emptyTargets: false
        )
        let b = BlockStatus.blocked(until: date).headerText(
            now: date,
            calendar: calendar,
            emptyTargets: false
        )
        #expect(a == b)
        #expect(!a.isEmpty)
    }
}
