import Foundation

/// Computed blocking state for the status header.
public enum BlockStatus: Equatable, Sendable {
    /// Targets are blocked until this local date (exclusive end of the merged window).
    case blocked(until: Date)
    /// Next block begins at this local date.
    case nextBlock(at: Date)
    /// No enabled schedules exist.
    case noSchedules

    public func headerText(
        now: Date = Date(),
        calendar: Calendar = .current,
        emptyTargets: Bool
    ) -> String {
        if emptyTargets {
            return "Choose apps or websites to block"
        }
        switch self {
        case .blocked(let until):
            return "Blocked until \(Self.formatTime(until, calendar: calendar))"
        case .nextBlock(let at):
            return "Next block \(Self.formatNextBlock(at, now: now, calendar: calendar))"
        case .noSchedules:
            // Targets exist but nothing will enforce until a window is added/enabled.
            return "Add a schedule to start blocking"
        }
    }

    private static func formatTime(_ date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(hour: comps.hour ?? 0, minute: comps.minute ?? 0).displayString
    }

    private static func formatNextBlock(_ date: Date, now: Date, calendar: Calendar) -> String {
        let time = formatTime(date, calendar: calendar)
        if calendar.isDate(date, inSameDayAs: now) {
            return "today at \(time)"
        }
        let weekdayIndex = calendar.component(.weekday, from: date)
        let weekday = Weekday(rawValue: weekdayIndex)?.fullName ?? ""
        return "\(weekday) at \(time)"
    }
}
