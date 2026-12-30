import SwiftUI
import AppBlockerCore

public struct ScheduleEditorView: View {
    @State private var name: String
    @State private var selectedDays: Set<Weekday>
    @State private var startHour: Int
    @State private var startMinute: Int
    @State private var endHour: Int
    @State private var endMinute: Int
    @State private var validationMessage: String?

    private let existingID: UUID?
    private let onSave: (ScheduleWindow) -> Void
    private let onCancel: () -> Void

    public init(
        window: ScheduleWindow?,
        onSave: @escaping (ScheduleWindow) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let seed = window ?? ScheduleWindow(
            weekdays: Weekday.weekdays,
            start: TimeOfDay(hour: 10, minute: 0),
            end: TimeOfDay(hour: 12, minute: 0)
        )
        self.existingID = window?.id
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: seed.name)
        _selectedDays = State(initialValue: seed.weekdays)
        _startHour = State(initialValue: seed.start.hour)
        _startMinute = State(initialValue: seed.start.minute)
        _endHour = State(initialValue: seed.end.hour)
        _endMinute = State(initialValue: seed.end.minute)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            Text(existingID == nil ? "New schedule" : "Edit schedule")
                .font(DS.Typography.title)

            VStack(alignment: .leading, spacing: DS.Space.x2) {
                Text("Name")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                DSInput("Morning", text: $name)
            }

            VStack(alignment: .leading, spacing: DS.Space.x2) {
                Text("Days")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: DS.Space.x2) {
                    ForEach(Weekday.allCases, id: \.self) { day in
                        dayChip(day)
                    }
                }
            }

            HStack(spacing: DS.Space.x4) {
                timePicker(title: "Start", hour: $startHour, minute: $startMinute)
                timePicker(title: "End", hour: $endHour, minute: $endMinute)
            }

            Text("Start is inclusive and end is exclusive. If end is earlier than start, the window continues overnight.")
                .font(DS.Typography.caption)
                .foregroundStyle(DSAdaptive.mutedForeground)

            if let validationMessage {
                Text(validationMessage)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.destructive)
            }

            HStack {
                DSButton("Cancel", variant: .ghost, action: onCancel)
                DSButton("Save", variant: .primary, action: save)
            }
        }
        .padding(DS.Space.x4)
        .dsScreen()
    }

    private func dayChip(_ day: Weekday) -> some View {
        let selected = selectedDays.contains(day)
        return Button {
            if selected {
                selectedDays.remove(day)
            } else {
                selectedDays.insert(day)
            }
        } label: {
            Text(day.shortName)
                .font(DS.Typography.caption)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.x2)
                .foregroundStyle(selected ? DSAdaptive.primaryForeground : DSAdaptive.foreground)
                .background(selected ? DSAdaptive.primary : DSAdaptive.muted)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func timePicker(title: String, hour: Binding<Int>, minute: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.x2) {
            Text(title)
                .font(DS.Typography.caption)
                .foregroundStyle(DSAdaptive.mutedForeground)
            HStack {
                Picker("Hour", selection: hour) {
                    ForEach(0..<24, id: \.self) { value in
                        Text(String(format: "%02d", value)).tag(value)
                    }
                }
                .labelsHidden()
                Text(":")
                Picker("Minute", selection: minute) {
                    ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { value in
                        Text(String(format: "%02d", value)).tag(value)
                    }
                }
                .labelsHidden()
            }
            .padding(DS.Space.x2)
            .background(DSAdaptive.muted)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func save() {
        let window = ScheduleWindow(
            id: existingID ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            weekdays: selectedDays,
            start: TimeOfDay(hour: startHour, minute: startMinute),
            end: TimeOfDay(hour: endHour, minute: endMinute),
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
}
