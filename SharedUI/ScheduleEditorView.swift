import SwiftUI
import AppBlockerCore

public struct ScheduleEditorView: View {
    @State private var name: String
    @State private var selectedDays: Set<Weekday>
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var validationMessage: String?

    private let existingID: UUID?
    private let onSave: (ScheduleWindow) -> Void
    private let onCancel: () -> Void
    private let calendar: Calendar

    public init(
        window: ScheduleWindow?,
        onSave: @escaping (ScheduleWindow) -> Void,
        onCancel: @escaping () -> Void,
        calendar: Calendar = .current
    ) {
        let seed = window ?? ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        self.existingID = window?.id
        self.onSave = onSave
        self.onCancel = onCancel
        self.calendar = calendar
        _name = State(initialValue: seed.name)
        _selectedDays = State(initialValue: seed.weekdays)
        _startDate = State(initialValue: Self.date(from: seed.start, calendar: calendar))
        _endDate = State(initialValue: Self.date(from: seed.end, calendar: calendar))
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Morning focus", text: $name)
                } header: {
                    Text("Name")
                }

                Section {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: DS.Space.x2), count: 4),
                        spacing: DS.Space.x2
                    ) {
                        ForEach(Weekday.allCases, id: \.self) { day in
                            DSDayChip(day.shortName, isSelected: selectedDays.contains(day)) {
                                if selectedDays.contains(day) {
                                    selectedDays.remove(day)
                                } else {
                                    selectedDays.insert(day)
                                }
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: DS.Space.x3, leading: DS.Space.x4, bottom: DS.Space.x3, trailing: DS.Space.x4))
                    .listRowBackground(Color.clear)
                } header: {
                    Text("Days")
                }

                Section {
                    DatePicker("Starts", selection: $startDate, displayedComponents: .hourAndMinute)
                    DatePicker("Ends", selection: $endDate, displayedComponents: .hourAndMinute)
                } header: {
                    Text("Time")
                } footer: {
                    Text(overnightHint)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage)
                            .font(DS.Typography.callout)
                            .foregroundStyle(DSAdaptive.destructive)
                    }
                }
            }
            .navigationTitle(existingID == nil ? "New schedule" : "Edit schedule")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var overnightHint: String {
        let start = timeOfDay(from: startDate)
        let end = timeOfDay(from: endDate)
        if end.hour < start.hour || (end.hour == start.hour && end.minute < start.minute) {
            return "End is earlier than start — this window continues overnight into the next day. Start is inclusive; end is exclusive."
        }
        return "Start is inclusive and end is exclusive. If end is earlier than start, the window continues overnight."
    }

    private func save() {
        let start = timeOfDay(from: startDate)
        let end = timeOfDay(from: endDate)
        let window = ScheduleWindow(
            id: existingID ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            weekdays: selectedDays,
            start: start,
            end: end,
            isEnabled: true
        )
        switch ScheduleValidator.validate(window) {
        case .failure(.emptyWeekdays):
            validationMessage = "Select at least one day."
        case .failure(.identicalStartAndEnd):
            validationMessage = "Start and end must be different."
        case .success:
            validationMessage = nil
            onSave(window)
        }
    }

    private func timeOfDay(from date: Date) -> TimeOfDay {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let minute = comps.minute ?? 0
        // Snap to 5-minute grid for stable schedule storage.
        let snapped = (minute / 5) * 5
        return TimeOfDay(hour: comps.hour ?? 0, minute: snapped)
    }

    private static func date(from time: TimeOfDay, calendar: Calendar) -> Date {
        calendar.date(
            bySettingHour: time.hour,
            minute: time.minute,
            second: 0,
            of: calendar.startOfDay(for: Date())
        ) ?? Date()
    }
}
