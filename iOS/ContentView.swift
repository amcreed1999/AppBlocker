import SwiftUI
import FamilyControls
import UIKit
import AppBlockerCore

struct ContentView: View {
    @Bindable var model: AppModel

    private var mood: DSAtmosphereMood {
        if model.isFocusSessionActive {
            return model.activeFocusSession?.phase == .onBreak ? .idle : .blocking
        }
        return .from(
            isBlocked: model.viewModel.isBlockedNow(),
            isProtectionOff: !model.viewModel.authorizationOK
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.x8) {
                    StatusHeaderView(
                        text: model.isFocusSessionActive
                            ? focusStatusText
                            : model.viewModel.statusHeader,
                        isProtectionOff: !model.viewModel.authorizationOK,
                        isBlocked: model.isFocusSessionActive
                            ? model.activeFocusSession?.shieldsShouldApply == true
                            : model.viewModel.isBlockedNow(),
                        onRestoreProtection: { model.restoreProtection() }
                    )
                    .padding(.top, DS.Space.x2)

                    if let session = model.activeFocusSession, session.isActive {
                        FocusSessionActiveView(
                            session: session,
                            now: model.sessionClock,
                            onTakeBreak: { model.takeFocusBreak() },
                            onEndFlexible: { model.endFocusFlexible() },
                            onBeginDeliberateWait: { model.beginDeliberateEnd() },
                            onCancelDeliberateWait: { model.cancelDeliberateEnd() },
                            onConfirmDeliberate: { model.confirmDeliberateEnd(phrase: $0) }
                        )
                    } else {
                        FocusSessionStartCard(
                            selectedPresetMinutes: $model.sessionPresetMinutes,
                            customMinutes: $model.sessionCustomMinutes,
                            strictness: $model.sessionStrictness,
                            maxBreaks: $model.sessionMaxBreaks,
                            breakMinutes: $model.sessionBreakMinutes,
                            canStart: model.hasBlockTargets && model.viewModel.authorizationOK,
                            onStart: { model.startFocusSession() }
                        )
                    }

                    if let message = model.sessionErrorMessage {
                        Text(message)
                            .font(DS.Typography.caption)
                            .foregroundStyle(DSAdaptive.destructive)
                            .accessibilityLabel(message)
                    }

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
                .padding(.horizontal, DS.Space.x5)
                .padding(.bottom, DS.Space.x10)
            }
            .navigationTitle("AppBlocker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.isPickerPresented = true
                    } label: {
                        Image(systemName: "plus.app")
                    }
                    .accessibilityLabel("Choose apps and websites")
                }
            }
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
                .presentationDetents([.medium, .large])
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                model.refreshFocusSession()
                model.applyEnforcement()
            }
        }
        .dsScreen(mood: mood)
    }

    private var focusStatusText: String {
        guard let session = model.activeFocusSession else {
            return model.viewModel.statusHeader
        }
        if session.phase == .onBreak {
            return "Break · \(session.countdownLabel(now: model.sessionClock))"
        }
        return "Focus · \(session.countdownLabel(now: model.sessionClock))"
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            HStack {
                DSSectionHeader("Apps", systemImage: "app.badge")
                Spacer(minLength: DS.Space.x2)
                Button {
                    model.isPickerPresented = true
                } label: {
                    Label("Choose", systemImage: "plus.circle")
                        .font(DS.Typography.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, DS.Space.x3)
                        .padding(.vertical, DS.Space.x2)
                }
                .dsGlass(cornerRadius: DS.Radius.full, interactive: true)
                .accessibilityLabel("Choose apps")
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
                            ? "Websites are listed below. Blocking runs during schedules or a focus session."
                            : "Pick apps with the system Screen Time picker, or add websites below. Blocking runs during schedules or a focus session.",
                        systemImage: "app.badge"
                    )
                } else {
                    VStack(alignment: .leading, spacing: DS.Space.x2) {
                        Label(selectionSummary, systemImage: "checkmark.shield.fill")
                            .font(DS.Typography.body)
                            .foregroundStyle(DSAdaptive.foreground)
                        Text("Used by schedules and focus sessions.")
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
