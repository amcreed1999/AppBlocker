import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Observation
import AppBlockerCore

@MainActor
@Observable
final class AppModel {
    let viewModel: BlocklistViewModel
    var selection = FamilyActivitySelection()
    var isPickerPresented = false
    var editingSchedule: ScheduleWindow?
    var isEditorPresented = false
    var draftWebsite = ""
    var websiteValidationMessage: String?

    // Focus session composer state
    var sessionPresetMinutes: Int? = 25
    var sessionCustomMinutes: Int = 25
    var sessionStrictness: FocusStrictness = .flexible
    var sessionMaxBreaks: Int = 2
    var sessionBreakMinutes: Int = 5
    var activeFocusSession: FocusSessionSnapshot?
    var sessionClock: Date = .now
    var sessionErrorMessage: String?

    private let center = AuthorizationCenter.shared
    private let activityCenter = DeviceActivityCenter()
    private let store = ManagedSettingsStore()
    private let focus = FocusSessionController.shared
    @ObservationIgnored private var sessionTickTask: Task<Void, Never>?

    init() {
        let fileStore: any BlocklistStoring
        if let shared = AppGroupBlocklistStore.make() {
            fileStore = shared
        } else if let disk = try? FileBlocklistStore.defaultStore() {
            fileStore = disk
        } else {
            fileStore = InMemoryBlocklistStore()
        }
        self.viewModel = BlocklistViewModel(store: fileStore)
        if let restored = FamilyControlsBridge.loadSelection() {
            selection = restored
        }
        syncExternalTargets()
    }

    var hasBlockTargets: Bool {
        !selection.applicationTokens.isEmpty
            || !selection.categoryTokens.isEmpty
            || !selection.webDomainTokens.isEmpty
            || viewModel.blocklist.hasSelectedWebsites
    }

    var isFocusSessionActive: Bool {
        activeFocusSession?.isActive == true
    }

    var pickerWebsiteSummary: String? {
        let count = selection.webDomainTokens.count
        guard count > 0 else { return nil }
        return "\(count) site\(count == 1 ? "" : "s") from Screen Time picker"
    }

    func bootstrap() async {
        await refreshAuthorization()
        viewModel.start()
        refreshFocusSession()
        applyEnforcement()
        startSessionTicker()
    }

    func refreshFocusSession() {
        activeFocusSession = focus.refresh()
        sessionClock = .now
        if activeFocusSession == nil {
            // Session may have just finished — re-apply schedule shields.
        }
    }

    func startFocusSession() {
        sessionErrorMessage = nil
        let minutes = sessionPresetMinutes ?? sessionCustomMinutes
        let config = FocusSessionConfig(
            plannedDurationSeconds: max(1, minutes) * 60,
            strictness: sessionStrictness,
            maxBreaks: sessionMaxBreaks,
            breakDurationSeconds: sessionBreakMinutes * 60,
            useAllBlocklistTargets: true
        )
        do {
            try focus.start(
                config: config,
                selection: selection,
                typedWebsites: viewModel.blocklist.websites
            )
            refreshFocusSession()
            applyEnforcement()
        } catch let error as FocusSessionError {
            sessionErrorMessage = error.userMessage
        } catch {
            sessionErrorMessage = FocusSessionError.deviceActivityScheduleFailed.userMessage
        }
    }

    func takeFocusBreak() {
        do {
            try focus.takeBreak(
                selection: selection,
                typedWebsites: viewModel.blocklist.websites
            )
            refreshFocusSession()
            applyEnforcement()
        } catch let error as FocusSessionError {
            sessionErrorMessage = error.userMessage
        } catch {
            sessionErrorMessage = FocusSessionError.deviceActivityScheduleFailed.userMessage
        }
    }

    func endFocusFlexible() {
        do {
            try focus.endFlexible(
                selection: selection,
                typedWebsites: viewModel.blocklist.websites
            )
            refreshFocusSession()
            applyEnforcement()
        } catch {
            sessionErrorMessage = "Couldn’t end the session."
        }
    }

    func beginDeliberateEnd() {
        try? focus.beginDeliberateWait()
        refreshFocusSession()
    }

    func cancelDeliberateEnd() {
        try? focus.cancelDeliberateWait()
        refreshFocusSession()
    }

    func confirmDeliberateEnd(phrase: String) {
        do {
            try focus.confirmDeliberate(
                phrase: phrase,
                selection: selection,
                typedWebsites: viewModel.blocklist.websites
            )
            refreshFocusSession()
            applyEnforcement()
        } catch FocusSessionError.confirmationPhraseMismatch {
            sessionErrorMessage = "Phrase didn’t match. Type “end focus”."
        } catch FocusSessionError.earlyEndWaitIncomplete {
            sessionErrorMessage = "Wait for the countdown to finish."
        } catch {
            sessionErrorMessage = "Couldn’t end the session yet."
        }
    }

    private func startSessionTicker() {
        sessionTickTask?.cancel()
        sessionTickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                self.sessionClock = .now
                let before = self.activeFocusSession?.phase
                self.refreshFocusSession()
                if before != self.activeFocusSession?.phase {
                    self.applyEnforcement()
                }
            }
        }
    }

    func refreshAuthorization() async {
        let status = center.authorizationStatus
        if status == .approved {
            viewModel.authorizationOK = true
            return
        }
        do {
            try await center.requestAuthorization(for: .individual)
            viewModel.authorizationOK = center.authorizationStatus == .approved
        } catch {
            // Snapshot before hopping — keep the error local; don't send it across actors.
            let message = String(describing: error)
            _ = message
            viewModel.authorizationOK = false
        }
        viewModel.refreshStatus()
    }

    func restoreProtection() {
        Task { @MainActor [weak self] in
            await self?.refreshAuthorization()
            self?.applyEnforcement()
        }
    }

    func commitSelection() {
        FamilyControlsBridge.saveSelection(selection)
        let names = selection.applicationTokens.map { _ in "Selected app" }
        // Persist opaque token count so the core blocklist knows apps exist.
        let tokens = selection.applicationTokens.map { token -> Data in
            // FamilyActivitySelection is the source of truth in the app group;
            // core only needs a non-empty marker list for empty-state copy.
            var hasher = Hasher()
            hasher.combine(token)
            var value = hasher.finalize()
            return withUnsafeBytes(of: &value) { Data($0) }
        }
        viewModel.setApps(tokens: tokens, displayNames: names)
        syncExternalTargets()
        applyEnforcement()
    }

    func addDraftWebsite() {
        let raw = draftWebsite
        if viewModel.addWebsite(raw) {
            draftWebsite = ""
            websiteValidationMessage = nil
            applyEnforcement()
        } else if BlockedDomain.normalize(raw) == nil {
            websiteValidationMessage = "Enter a valid domain such as reddit.com."
        } else {
            websiteValidationMessage = "That site is already on the list."
        }
    }

    func removeWebsite(_ domain: String) {
        viewModel.removeWebsite(domain)
        applyEnforcement()
    }

    func saveSchedule(_ window: ScheduleWindow) {
        do {
            try viewModel.upsertSchedule(window)
            applyEnforcement()
            isEditorPresented = false
            editingSchedule = nil
        } catch let error as ScheduleValidationError {
            _ = error
        } catch {
            _ = error
        }
    }

    func deleteSchedule(id: UUID) {
        viewModel.deleteSchedule(id: id)
        applyEnforcement()
    }

    func setScheduleEnabled(id: UUID, enabled: Bool) {
        viewModel.setScheduleEnabled(id: id, enabled: enabled)
        applyEnforcement()
    }

    /// Apply or clear shields immediately, and (re)register DeviceActivity schedules
    /// so enforcement continues while the main app is closed.
    func applyEnforcement() {
        syncExternalTargets()
        refreshFocusSession()
        let typedWebsites = viewModel.blocklist.websites

        // Focus session wins over recurring schedules while active.
        if let session = activeFocusSession, session.isActive {
            focus.syncShields(selection: selection, typedWebsites: typedWebsites)
        } else {
            let blockedNow = viewModel.isBlockedNow()
            let applicationTokens = selection.applicationTokens
            let categoryTokens = selection.categoryTokens
            let webDomainTokens = selection.webDomainTokens

            if blockedNow, viewModel.authorizationOK {
                applyAppShields(
                    applicationTokens: applicationTokens,
                    categoryTokens: categoryTokens
                )
                applyWebShields(
                    webDomainTokens: webDomainTokens,
                    typedWebsites: typedWebsites
                )
            } else {
                clearShields()
            }
        }

        do {
            try DeviceActivityScheduler.shared.reschedule(
                windows: viewModel.blocklist.schedules,
                center: activityCenter,
                preservingFocusActivities: true
            )
        } catch {
            // DeviceActivity schedule registration failed; immediate shields still apply.
            let message = String(describing: error)
            _ = message
        }
    }

    private func syncExternalTargets() {
        let hasPickerTargets =
            !selection.applicationTokens.isEmpty
            || !selection.categoryTokens.isEmpty
            || !selection.webDomainTokens.isEmpty
        viewModel.hasExternalBlockTargets = hasPickerTargets
        viewModel.refreshStatus()
    }

    private func applyAppShields(
        applicationTokens: Set<ApplicationToken>,
        categoryTokens: Set<ActivityCategoryToken>
    ) {
        if applicationTokens.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = applicationTokens
        }
        if categoryTokens.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(categoryTokens)
        }
    }

    private func applyWebShields(
        webDomainTokens: Set<WebDomainToken>,
        typedWebsites: [String]
    ) {
        if webDomainTokens.isEmpty {
            store.shield.webDomains = nil
        } else {
            store.shield.webDomains = webDomainTokens
        }

        // Typed domains use the web-content filter (not FamilyActivity tokens).
        let managedDomains = Set(typedWebsites.map { WebDomain(domain: $0) })
        if managedDomains.isEmpty {
            store.webContent.blockedByFilter = nil
        } else {
            store.webContent.blockedByFilter = .specific(managedDomains)
        }
    }

    private func clearShields() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.webContent.blockedByFilter = nil
        store.clearAllSettings()
    }
}

/// Persist FamilyActivitySelection in the shared app group.
enum FamilyControlsBridge {
    static func saveSelection(_ selection: FamilyActivitySelection) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        // Snapshot encode on this actor before writing.
        let encoded = try? JSONEncoder().encode(selection)
        defaults.set(encoded, forKey: AppConstants.selectionDefaultsKey)
    }

    static func loadSelection() -> FamilyActivitySelection? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: AppConstants.selectionDefaultsKey)
        else {
            return nil
        }
        return try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
    }
}

struct AppGroupBlocklistStore: BlocklistStoring, @unchecked Sendable {
    let defaults: UserDefaults
    let key: String

    static func make() -> AppGroupBlocklistStore? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return nil }
        return AppGroupBlocklistStore(defaults: defaults, key: AppConstants.blocklistDefaultsKey)
    }

    func load() throws -> Blocklist {
        guard let data = defaults.data(forKey: key) else { return Blocklist() }
        return try JSONDecoder().decode(Blocklist.self, from: data)
    }

    func save(_ blocklist: Blocklist) throws {
        let data = try JSONEncoder().encode(blocklist)
        defaults.set(data, forKey: key)
    }
}
