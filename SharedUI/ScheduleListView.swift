import SwiftUI
import AppBlockerCore

public struct ScheduleListView: View {
    public let schedules: [ScheduleWindow]
    public var onToggle: (UUID, Bool) -> Void
    public var onEdit: (ScheduleWindow) -> Void
    public var onDelete: (UUID) -> Void
    public var onAdd: () -> Void

    public init(
        schedules: [ScheduleWindow],
        onToggle: @escaping (UUID, Bool) -> Void,
        onEdit: @escaping (ScheduleWindow) -> Void,
        onDelete: @escaping (UUID) -> Void,
        onAdd: @escaping () -> Void
    ) {
        self.schedules = schedules
        self.onToggle = onToggle
        self.onEdit = onEdit
        self.onDelete = onDelete
        self.onAdd = onAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.x3) {
            HStack {
                Text("Schedules")
                    .font(DS.Typography.headline)
                Spacer()
                DSButton("Add", variant: .secondary, size: .sm, action: onAdd)
                    .frame(width: 88)
            }

            if schedules.isEmpty {
                DSEmptyState(
                    title: "No schedules yet",
                    message: "Add a recurring window such as weekdays 10:00–12:00.",
                    systemImage: "calendar"
                )
            } else {
                ForEach(schedules) { window in
                    DSCard {
                        VStack(alignment: .leading, spacing: DS.Space.x2) {
                            HStack {
                                Text(window.name.isEmpty ? "Untitled" : window.name)
                                    .font(DS.Typography.headline)
                                Spacer()
                                Toggle(
                                    "",
                                    isOn: Binding(
                                        get: { window.isEnabled },
                                        set: { onToggle(window.id, $0) }
                                    )
                                )
                                .labelsHidden()
                                .tint(DSAdaptive.primary)
                            }
                            Text("\(window.daySummary) · \(window.timeSummary)")
                                .font(DS.Typography.callout)
                                .foregroundStyle(DSAdaptive.mutedForeground)
                            HStack(spacing: DS.Space.x2) {
                                DSButton("Edit", variant: .outline, size: .sm) {
                                    onEdit(window)
                                }
                                DSButton("Delete", variant: .ghost, size: .sm) {
                                    onDelete(window.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
