import Foundation
import AppKit
import Observation
import AppBlockerCore
import SwiftUI

@MainActor
@Observable
final class MacAppModel {
    let viewModel: BlocklistViewModel
    var editingSchedule: ScheduleWindow?
    var isEditorPresented = false
    var availableApps: [MacAppInfo] = []
    var showBlockNotice = false
    var blockedAppName: String = ""

    var menuBarSymbol: String {
        if viewModel.isBlockedNow() { return "shield.fill" }
        return "shield"
    }

    private let noticeController = BlockNoticeController()

    init() {
        let store: any BlocklistStoring
        if let disk = try? FileBlocklistStore.defaultStore(appSupportSubdirectory: "AppBlockerMac") {
            store = disk
        } else {
            store = InMemoryBlocklistStore()
        }
        self.viewModel = BlocklistViewModel(store: store)
        refreshInstalledApps()
    }

    func start() {
        viewModel.authorizationOK = true
        viewModel.start()
        recheckForeground()
    }

    func stop() {
        viewModel.stop()
        noticeController.hide()
    }

    func refreshInstalledApps() {
        // Prefer Launch Services / Applications folder listing — no Accessibility.
        let urls = FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask)
            + FileManager.default.urls(for: .applicationDirectory, in: .systemDomainMask)
            + FileManager.default.urls(for: .applicationDirectory, in: .userDomainMask)

        var seen = Set<String>()
        var apps: [MacAppInfo] = []
        for dir in urls {
            guard let items = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }
            for url in items where url.pathExtension == "app" {
                guard let bundle = Bundle(url: url),
                      let bundleID = bundle.bundleIdentifier,
                      seen.insert(bundleID).inserted
                else { continue }
                // Never allow blocking AppBlocker itself.
                if bundleID == AppConstants.macBundleID { continue }
                let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                    ?? url.deletingPathExtension().lastPathComponent
                apps.append(MacAppInfo(bundleID: bundleID, name: name, url: url))
            }
        }
        availableApps = apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func toggleApp(_ app: MacAppInfo) {
        let token = Data(app.bundleID.utf8)
        if let index = viewModel.blocklist.appTokens.firstIndex(of: token) {
            viewModel.updateBlocklist { list in
                list.appTokens.remove(at: index)
                if index < list.appDisplayNames.count {
                    list.appDisplayNames.remove(at: index)
                }
            }
        } else {
            viewModel.updateBlocklist { list in
                list.appTokens.append(token)
                list.appDisplayNames.append(app.name)
            }
        }
        recheckForeground()
    }

    func isSelected(_ app: MacAppInfo) -> Bool {
        viewModel.blocklist.appTokens.contains(Data(app.bundleID.utf8))
    }

    func saveSchedule(_ window: ScheduleWindow) {
        do {
            try viewModel.upsertSchedule(window)
            isEditorPresented = false
            editingSchedule = nil
            recheckForeground()
        } catch {
            _ = error
        }
    }

    func deleteSchedule(id: UUID) {
        viewModel.deleteSchedule(id: id)
        recheckForeground()
    }

    func setScheduleEnabled(id: UUID, enabled: Bool) {
        viewModel.setScheduleEnabled(id: id, enabled: enabled)
        recheckForeground()
    }

    func recheckForeground() {
        // Snapshot frontmost app identifiers before deciding.
        let front = NSWorkspace.shared.frontmostApplication
        let bundleID = front?.bundleIdentifier
        let localizedName = front?.localizedName
        handleForegroundApp(bundleID: bundleID, localizedName: localizedName)
    }

    func handleForegroundApp(bundleID: String?, localizedName: String?) {
        guard viewModel.isBlockedNow(),
              let bundleID,
              bundleID != AppConstants.macBundleID,
              viewModel.blocklist.appTokens.contains(Data(bundleID.utf8))
        else {
            showBlockNotice = false
            noticeController.hide()
            return
        }

        blockedAppName = localizedName ?? bundleID
        showBlockNotice = true
        let untilText: String
        if case .blocked(let until) = viewModel.status {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            untilText = formatter.string(from: until)
        } else {
            untilText = "later"
        }

        // Redirect focus without quitting the blocked app or discarding work.
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            // hide() keeps windows and unsaved documents; it does not force-quit.
            _ = running.hide()
        }
        noticeController.show(appName: blockedAppName, untilText: untilText)
    }
}

struct MacAppInfo: Identifiable, Hashable, Sendable {
    var id: String { bundleID }
    let bundleID: String
    let name: String
    let url: URL
}
