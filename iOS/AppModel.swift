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

    private let center = AuthorizationCenter.shared
    private let activityCenter = DeviceActivityCenter()
    private let store = ManagedSettingsStore()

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
    }

    func bootstrap() async {
        await refreshAuthorization()
        viewModel.start()
        applyEnforcement()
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
        let blockedNow = viewModel.isBlockedNow()
        let applicationTokens = selection.applicationTokens
        let categoryTokens = selection.categoryTokens
        let hasSelection = !applicationTokens.isEmpty || !categoryTokens.isEmpty
        if blockedNow, viewModel.authorizationOK, hasSelection {
            // Assign with if/else (not `??` / ternaries of mixed concrete types).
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
        } else {
            clearShields()
        }

        do {
            try DeviceActivityScheduler.shared.reschedule(
                windows: viewModel.blocklist.schedules,
                center: activityCenter
            )
        } catch {
            // DeviceActivity schedule registration failed; immediate shields still apply.
            let message = String(describing: error)
            _ = message
        }
    }

    private func clearShields() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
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
