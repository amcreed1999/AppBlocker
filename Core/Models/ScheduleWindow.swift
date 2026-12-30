import Foundation

/// One recurring block window: weekdays + local start/end.
///
/// Start is inclusive and end is exclusive. When `end < start`, the window
/// continues overnight into the next calendar day.
public struct ScheduleWindow: Identifiable, Codable, Sendable, Hashable {
    public var id: UUID
    public var name: String
    public var weekdays: Set<Weekday>
    public var start: TimeOfDay
    public var end: TimeOfDay
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        name: String = "",
        weekdays: Set<Weekday>,
        start: TimeOfDay,
        end: TimeOfDay,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.weekdays = weekdays
        self.start = start
        self.end = end
        self.isEnabled = isEnabled
    }

    public var isOvernight: Bool {
        end < start
    }

    public var daySummary: String {
        let ordered = Weekday.allCases.filter { weekdays.contains($0) }
        if ordered == [.monday, .tuesday, .wednesday, .thursday, .friday] {
            return "Weekdays"
        }
        if ordered.count == 7 {
            return "Every day"
        }
        return ordered.map(\.shortName).joined(separator: ", ")
    }

    public var timeSummary: String {
        "\(start.displayString)–\(end.displayString)"
    }
}

public enum ScheduleValidationError: Error, Equatable, Sendable {
    case emptyWeekdays
    case identicalStartAndEnd
}

public enum ScheduleValidator {
    /// Rejects identical start/end and empty day selection per the MVP spec.
    public static func validate(_ window: ScheduleWindow) -> Result<Void, ScheduleValidationError> {
        if window.weekdays.isEmpty {
            return .failure(.emptyWeekdays)
        }
        if window.start == window.end {
            return .failure(.identicalStartAndEnd)
        }
        return .success(())
    }
}

public extension Result where Failure == ScheduleValidationError {
    var error: ScheduleValidationError? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
