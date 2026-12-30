import Foundation

/// Minutes past local midnight in `[0, 1440)`.
public struct TimeOfDay: Codable, Sendable, Hashable, Comparable {
    public let minutesPastMidnight: Int

    public var hour: Int { minutesPastMidnight / 60 }
    public var minute: Int { minutesPastMidnight % 60 }

    public init(hour: Int, minute: Int) {
        precondition((0..<24).contains(hour), "hour must be 0...23")
        precondition((0..<60).contains(minute), "minute must be 0...59")
        self.minutesPastMidnight = hour * 60 + minute
    }

    public init(minutesPastMidnight: Int) {
        precondition((0..<1_440).contains(minutesPastMidnight), "minutes must be 0..<1440")
        self.minutesPastMidnight = minutesPastMidnight
    }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.minutesPastMidnight < rhs.minutesPastMidnight
    }

    /// Formats as `H:mm` / `HH:mm` in 24-hour style matching the status copy in the spec.
    public var displayString: String {
        String(format: "%d:%02d", hour, minute)
    }

    public static func from(date: Date, calendar: Calendar) -> TimeOfDay {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(hour: comps.hour ?? 0, minute: comps.minute ?? 0)
    }
}
