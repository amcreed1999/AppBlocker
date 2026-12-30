import Foundation

/// Half-open `[start, end)` absolute interval used while evaluating schedules.
public struct ScheduleInterval: Equatable, Sendable, Comparable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        precondition(start < end, "interval must be non-empty and ordered")
        self.start = start
        self.end = end
    }

    public static func < (lhs: ScheduleInterval, rhs: ScheduleInterval) -> Bool {
        if lhs.start != rhs.start { return lhs.start < rhs.start }
        return lhs.end < rhs.end
    }

    public func contains(_ date: Date) -> Bool {
        start <= date && date < end
    }

    /// True when intervals overlap or touch with no gap (end == other.start).
    public func merges(with other: ScheduleInterval) -> Bool {
        start <= other.end && other.start <= end
    }

    public func union(with other: ScheduleInterval) -> ScheduleInterval {
        ScheduleInterval(
            start: min(start, other.start),
            end: max(end, other.end)
        )
    }
}

public enum ScheduleMerger {
    /// Merge overlapping or back-to-back intervals so consecutive windows leave no gap.
    public static func merge(_ intervals: [ScheduleInterval]) -> [ScheduleInterval] {
        guard !intervals.isEmpty else { return [] }
        let sorted = intervals.sorted()
        var result: [ScheduleInterval] = []
        var current = sorted[0]
        for next in sorted.dropFirst() {
            if current.merges(with: next) {
                current = current.union(with: next)
            } else {
                result.append(current)
                current = next
            }
        }
        result.append(current)
        return result
    }
}
