import SwiftUI
import AppKit
import AppBlockerCore

struct MacSettingsView: View {
    @Bindable var model: MacAppModel
    @State private var appSearch = ""
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.x5) {
                Text("AppBlocker")
                    .font(DS.Typography.largeTitle)

                StatusHeaderView(
                    text: model.viewModel.statusHeader,
                    isProtectionOff: false,
                    isBlocked: model.viewModel.isBlockedNow()
                )

                if !model.deniedBrowserNames.isEmpty {
                    automationDeniedCard
                }

                appsSection
                WebsiteListView(
                    websites: model.viewModel.blocklist.websites,
                    draftDomain: $model.draftWebsite,
                    validationMessage: model.websiteValidationMessage,
                    onAdd: { model.addDraftWebsite() },
                    onRemove: { model.removeWebsite($0) }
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
            .padding(DS.Space.x5)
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
            .frame(width: 420, height: 520)
        }
        .onAppear {
            if let delegate = NSApp.delegate as? AppDelegate {
                delegate.attach(model: model)
            }
        }
    }

    private var automationDeniedCard: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DS.Space.x3) {
                DSBadge("Automation off", variant: .warning)
                Text("Can’t check: \(model.deniedBrowserNames.joined(separator: ", "))")
                    .font(DS.Typography.headline)
                Text("macOS blocked Apple Events for these browsers. Allow AppBlocker under System Settings → Privacy & Security → Automation, then retry.")
                    .font(DS.Typography.callout)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                HStack(spacing: DS.Space.x2) {
                    DSButton("Open System Settings", variant: .secondary, size: .sm) {
                        model.openAutomationSettings()
                    }
                    DSButton("Retry", variant: .outline, size: .sm) {
                        model.retryBrowserAutomation()
                    }
                }
            }
        }
    }

    private var filteredApps: [MacAppInfo] {
        let selectedIDs = Set(model.viewModel.blocklist.appTokens.compactMap {
            String(data: $0, encoding: .utf8)
        })
        let base = model.availableApps
        if appSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // Show selected apps first, then a short browse list.
            let selected = base.filter { selectedIDs.contains($0.bundleID) }
            let rest = Array(base.filter { !selectedIDs.contains($0.bundleID) }.prefix(40))
            return selected + rest
        }
        return base.filter {
            $0.name.localizedCaseInsensitiveContains(appSearch)
                || $0.bundleID.localizedCaseInsensitiveContains(appSearch)
        }
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.x3) {
            Text("Blocked apps")
                .font(DS.Typography.headline)

            DSInput("Search applications", text: $appSearch)

            if model.viewModel.blocklist.appTokens.isEmpty {
                let hasWebsites = model.viewModel.blocklist.hasSelectedWebsites
                DSEmptyState(
                    title: hasWebsites ? "No apps selected" : "Choose apps or websites to block",
                    message: hasWebsites
                        ? "Websites are listed below. Blocking only runs during a schedule."
                        : "Select apps installed on this Mac, or add websites below. Blocking only runs during a schedule.",
                    systemImage: "app.badge"
                )
            }

            DSCard {
                VStack(alignment: .leading, spacing: DS.Space.x2) {
                    ForEach(filteredApps) { app in
                        Toggle(isOn: Binding(
                            get: { model.isSelected(app) },
                            set: { _ in model.toggleApp(app) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name)
                                    .font(DS.Typography.body)
                                Text(app.bundleID)
                                    .font(DS.Typography.caption)
                                    .foregroundStyle(DSAdaptive.mutedForeground)
                            }
                        }
                        .tint(DSAdaptive.primary)
                    }
                }
            }
        }
    }
}

struct MenuBarContent: View {
    @Bindable var model: MacAppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(model.viewModel.statusHeader) {}
            .disabled(true)
        Divider()
        Button("Settings…") {
            openWindow(id: "settings")
            NSApp.activate(ignoringOtherApps: true)
            if let delegate = NSApp.delegate as? AppDelegate {
                delegate.attach(model: model)
            }
        }
        Button("Recheck active app") {
            model.viewModel.refreshStatus()
            model.recheckForeground()
        }
        Divider()
        Button("Quit AppBlocker…") {
            if let delegate = NSApp.delegate as? AppDelegate {
                delegate.confirmQuit()
            }
        }
    }
}
