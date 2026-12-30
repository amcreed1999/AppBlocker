import SwiftUI
import FamilyControls
import AppBlockerCore

struct ContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.x5) {
                    Text("AppBlocker")
                        .font(DS.Typography.largeTitle)
                        .accessibilityAddTraits(.isHeader)

                    StatusHeaderView(
                        text: model.viewModel.statusHeader,
                        isProtectionOff: !model.viewModel.authorizationOK,
                        isBlocked: model.viewModel.isBlockedNow(),
                        onRestoreProtection: { model.restoreProtection() }
                    )

                    appsSection
                    WebsiteListView(
                        websites: model.viewModel.blocklist.websites,
                        draftDomain: $model.draftWebsite,
                        validationMessage: model.websiteValidationMessage,
                        onAdd: { model.addDraftWebsite() },
                        onRemove: { model.removeWebsite($0) },
                        pickerSummary: model.pickerWebsiteSummary,
                        onChooseFromSystem: { model.isPickerPresented = true }
                    )
                    ScheduleListView(
                        schedules: model.viewModel.blocklist.schedules,
                        onToggle: { id, enabled in
                            model.setScheduleEnabled(id: id, enabled: enabled)
                        },
                        onEdit: { window in
                            model.editingSchedule = window
                            model.isEditorPresented = true
                        },
                        onDelete: { id in
                            model.deleteSchedule(id: id)
                        },
                        onAdd: {
                            model.editingSchedule = nil
                            model.isEditorPresented = true
                        }
                    )
                }
                .padding(DS.Space.x4)
            }
            .navigationTitle("Distractions")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .familyActivityPicker(
                isPresented: $model.isPickerPresented,
                selection: $model.selection
            )
            .onChange(of: model.selection) { _, _ in
                model.commitSelection()
            }
            .sheet(isPresented: $model.isEditorPresented) {
                ScheduleEditorView(
                    window: model.editingSchedule,
                    onSave: { model.saveSchedule($0) },
                    onCancel: {
                        model.isEditorPresented = false
                        model.editingSchedule = nil
                    }
                )
            }
        }
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.x3) {
            HStack {
                Text("Blocked apps")
                    .font(DS.Typography.headline)
                Spacer()
                DSButton("Choose apps", variant: .secondary, size: .sm) {
                    model.isPickerPresented = true
                }
                .frame(width: 140)
            }

            DSCard {
                if model.selection.applicationTokens.isEmpty
                    && model.selection.categoryTokens.isEmpty
                {
                    DSEmptyState(
                        title: model.viewModel.blocklist.hasSelectedWebsites
                            || !model.selection.webDomainTokens.isEmpty
                            ? "No apps selected"
                            : "Choose apps or websites to block",
                        message: model.viewModel.blocklist.hasSelectedWebsites
                            || !model.selection.webDomainTokens.isEmpty
                            ? "Websites are listed below. Blocking only runs during a schedule."
                            : "Pick apps with the system Screen Time picker, or add websites below. Blocking only runs during a schedule.",
                        systemImage: "app.badge"
                    )
                } else {
                    VStack(alignment: .leading, spacing: DS.Space.x2) {
                        Text(selectionSummary)
                            .font(DS.Typography.body)
                        Text("Changes apply immediately.")
                            .font(DS.Typography.caption)
                            .foregroundStyle(DSAdaptive.mutedForeground)
                    }
                }
            }
        }
    }

    private var selectionSummary: String {
        let apps = model.selection.applicationTokens.count
        let categories = model.selection.categoryTokens.count
        var parts: [String] = []
        if apps > 0 { parts.append("\(apps) app\(apps == 1 ? "" : "s")") }
        if categories > 0 { parts.append("\(categories) categor\(categories == 1 ? "y" : "ies")") }
        return parts.joined(separator: ", ")
    }
}
