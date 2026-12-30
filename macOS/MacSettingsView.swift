import SwiftUI
import AppKit
import AppBlockerCore

enum MacSettingsSection: String, CaseIterable, Identifiable, Hashable {
    case home
    case apps
    case websites
    case schedules

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "Home"
        case .apps: "Apps"
        case .websites: "Websites"
        case .schedules: "Schedules"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "circle.hexagongrid.fill"
        case .apps: "app.badge"
        case .websites: "globe"
        case .schedules: "calendar"
        }
    }
}

struct MacSettingsView: View {
    @Bindable var model: MacAppModel
    @State private var section: MacSettingsSection = .home
    @State private var appSearch = ""

    private var mood: DSAtmosphereMood {
        if model.isFocusSessionActive {
            return model.activeFocusSession?.phase == .onBreak ? .idle : .blocking
        }
        return .from(isBlocked: model.viewModel.isBlockedNow(), isProtectionOff: false)
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                ForEach(MacSettingsSection.allCases) { item in
                    Label(item.title, systemImage: item.systemImage)
                        .tag(item)
                }
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 180, max: 220)
            .listStyle(.sidebar)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    DSAtmosphereBackground(mood: mood)
                        .ignoresSafeArea()
                }
        }
        .navigationSplitViewStyle(.balanced)
        .sheet(isPresented: $model.isEditorPresented) {
            ScheduleEditorView(
                window: model.editingSchedule,
                onSave: { model.saveSchedule($0) },
                onCancel: {
                    model.isEditorPresented = false
                    model.editingSchedule = nil
                }
            )
            .frame(width: 440, height: 540)
        }
        .onAppear {
            if let delegate = NSApp.delegate as? AppDelegate {
                delegate.attach(model: model)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch section {
        case .home:
            homePane
        case .apps:
            ScrollView {
                appsSection
                    .padding(DS.Space.x6)
            }
        case .websites:
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.x5) {
                    if !model.deniedBrowserNames.isEmpty {
                        automationDeniedCard
                    }
                    WebsiteListView(
                        websites: model.viewModel.blocklist.websites,
                        draftDomain: $model.draftWebsite,
                        validationMessage: model.websiteValidationMessage,
                        onAdd: { model.addDraftWebsite() },
                        onRemove: { model.removeWebsite($0) }
                    )
                }
                .padding(DS.Space.x6)
            }
        case .schedules:
            ScrollView {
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
                .padding(DS.Space.x6)
            }
        }
    }

    private var homePane: some View {
        ScrollView {
            VStack(spacing: DS.Space.x8) {
                StatusHeaderView(
                    text: model.isFocusSessionActive
                        ? focusStatusText
                        : model.viewModel.statusHeader,
                    isProtectionOff: false,
                    isBlocked: model.isBlockedNowIncludingSession
                )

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
                        canStart: model.hasBlockTargets,
                        onStart: { model.startFocusSession() }
                    )
                }

                if let message = model.sessionErrorMessage {
                    Text(message)
                        .font(DS.Typography.caption)
                        .foregroundStyle(DSAdaptive.destructive)
                }

                if !model.deniedBrowserNames.isEmpty {
                    automationDeniedCard
                }

                HStack(spacing: DS.Space.x3) {
                    quickLink(.apps, count: model.viewModel.blocklist.appTokens.count, noun: "app")
                    quickLink(.websites, count: model.viewModel.blocklist.websites.count, noun: "site")
                    quickLink(.schedules, count: model.viewModel.blocklist.schedules.count, noun: "schedule")
                }
            }
            .padding(DS.Space.x8)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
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

    private func quickLink(_ target: MacSettingsSection, count: Int, noun: String) -> some View {
        Button {
            section = target
        } label: {
            VStack(alignment: .leading, spacing: DS.Space.x2) {
                Image(systemName: target.systemImage)
                    .foregroundStyle(DSAdaptive.accent)
                Text(target.title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(DSAdaptive.foreground)
                Text("\(count) \(noun)\(count == 1 ? "" : "s")")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Space.x4)
        }
        .buttonStyle(.plain)
        .dsGlass(cornerRadius: DS.Radius.lg, interactive: true)
        .accessibilityLabel("\(target.title), \(count) \(noun)\(count == 1 ? "" : "s")")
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
        .accessibilityElement(children: .contain)
    }

    private var filteredApps: [MacAppInfo] {
        let selectedIDs = Set(model.viewModel.blocklist.appTokens.compactMap {
            String(data: $0, encoding: .utf8)
        })
        let base = model.availableApps
        if appSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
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
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            DSSectionHeader("Blocked apps", systemImage: "app.badge")

            DSInput("Search applications", text: $appSearch)
                .accessibilityLabel("Search applications")

            if model.viewModel.blocklist.appTokens.isEmpty {
                let hasWebsites = model.viewModel.blocklist.hasSelectedWebsites
                DSCard {
                    DSEmptyState(
                        title: hasWebsites ? "No apps selected" : "Choose apps or websites to block",
                        message: hasWebsites
                            ? "Websites are listed under Websites. Blocking only runs during a schedule."
                            : "Select apps installed on this Mac, or add websites. Blocking only runs during a schedule.",
                        systemImage: "app.badge"
                    )
                }
            }

            DSCard {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(filteredApps.enumerated()), id: \.element.id) { index, app in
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
                        .tint(DSAdaptive.accent)
                        .padding(.vertical, DS.Space.x2)
                        if index < filteredApps.count - 1 {
                            Divider().opacity(0.35)
                        }
                    }
                }
            }
        }
    }
}

/// Polished menu-bar popover — status orb, next change, Settings.
/// Fixed size + no pulsing orb so the window never jumps while open.
struct MenuBarPopoverView: View {
    @Bindable var model: MacAppModel
    @Environment(\.openWindow) private var openWindow

    private var mood: DSAtmosphereMood {
        if model.isFocusSessionActive {
            return model.activeFocusSession?.phase == .onBreak ? .idle : .blocking
        }
        return .from(isBlocked: model.viewModel.isBlockedNow(), isProtectionOff: false)
    }

    var body: some View {
        VStack(spacing: DS.Space.x4) {
            StatusHeaderView(
                text: model.isFocusSessionActive
                    ? (model.menuBarCountdownText.map { "Focus · \($0)" } ?? model.viewModel.statusHeader)
                    : model.viewModel.statusHeader,
                isProtectionOff: false,
                isBlocked: model.isBlockedNowIncludingSession,
                compact: true,
                animatesOrb: false
            )

            // Reserved strip so automation warnings don't resize the popover.
            Text(model.deniedBrowserNames.isEmpty
                 ? " "
                 : "Can’t check \(model.deniedBrowserNames.joined(separator: ", "))")
                .font(DS.Typography.caption)
                .foregroundStyle(
                    model.deniedBrowserNames.isEmpty
                        ? .clear
                        : DSAdaptive.blocked
                )
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .center)
                .accessibilityHidden(model.deniedBrowserNames.isEmpty)

            VStack(spacing: DS.Space.x2) {
                if !model.isFocusSessionActive {
                    Button {
                        model.startQuickSession(minutes: 25)
                    } label: {
                        Label("Start 25‑min focus", systemImage: "timer")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.Space.x3)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DSAdaptive.accent)
                    .disabled(!model.hasBlockTargets)
                    .accessibilityHint("Starts a flexible 25-minute focus session")
                } else if model.activeFocusSession.map({
                    FocusSessionEngine().canStartBreak($0, now: model.sessionClock)
                }) == true {
                    Button {
                        model.takeFocusBreak()
                    } label: {
                        Label("Take a break", systemImage: "cup.and.saucer")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.Space.x3)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DSAdaptive.accent)
                }

                Button {
                    openWindow(id: "settings")
                    NSApp.activate(ignoringOtherApps: true)
                    if let delegate = NSApp.delegate as? AppDelegate {
                        delegate.attach(model: model)
                    }
                } label: {
                    Label("Open Settings", systemImage: "gearshape")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.x3)
                }
                .buttonStyle(.bordered)

                Button {
                    model.viewModel.refreshStatus()
                    model.refreshFocusSession()
                    model.recheckForeground()
                } label: {
                    Label("Recheck active app", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.x2)
                }
                .buttonStyle(.bordered)

                Button(role: .destructive) {
                    if let delegate = NSApp.delegate as? AppDelegate {
                        delegate.confirmQuit()
                    }
                } label: {
                    Label("Quit AppBlocker…", systemImage: "xmark.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.x2)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(DS.Space.x5)
        .frame(width: 320, height: 420)
        .dsScreen(mood: mood)
        .onAppear {
            if let delegate = NSApp.delegate as? AppDelegate {
                delegate.attach(model: model)
            }
        }
    }
}
