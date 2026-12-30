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
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            HStack {
                DSSectionHeader("Schedules", systemImage: "calendar")
                Spacer(minLength: DS.Space.x2)
                Button(action: onAdd) {
                    Label("Add", systemImage: "plus")
                        .font(DS.Typography.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, DS.Space.x3)
                        .padding(.vertical, DS.Space.x2)
                }
                .dsGlass(cornerRadius: DS.Radius.full, interactive: true)
                .accessibilityLabel("Add schedule")
            }

            if schedules.isEmpty {
                DSCard {
                    DSEmptyState(
                        title: "No schedules yet",
                        message: "Add a recurring window such as weekdays 10:00–12:00. Blocking only runs during a schedule.",
                        systemImage: "calendar.badge.plus"
                    )
                }
            } else {
                ForEach(schedules) { window in
                    DSCard {
                        VStack(alignment: .leading, spacing: DS.Space.x3) {
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(window.name.isEmpty ? "Untitled" : window.name)
                                        .font(DS.Typography.headline)
                                    Text("\(window.daySummary) · \(window.timeSummary)")
                                        .font(DS.Typography.callout)
                                        .foregroundStyle(DSAdaptive.mutedForeground)
                                }
                                Spacer()
                                Toggle(
                                    "Enabled",
                                    isOn: Binding(
                                        get: { window.isEnabled },
                                        set: { onToggle(window.id, $0) }
                                    )
                                )
                                .labelsHidden()
                                .tint(DSAdaptive.accent)
                                .accessibilityLabel("Enable \(window.name.isEmpty ? "schedule" : window.name)")
                            }

                            HStack(spacing: DS.Space.x2) {
                                Button("Edit") { onEdit(window) }
                                    .buttonStyle(.bordered)
                                Button("Delete", role: .destructive) { onDelete(window.id) }
                                    .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
        }
    }
}
