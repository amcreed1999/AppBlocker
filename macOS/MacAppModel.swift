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
    var draftWebsite = ""
    var websiteValidationMessage: String?
    /// Display names of browsers that denied Apple Events automation.
    var deniedBrowserNames: [String] = []

    // Focus session composer
    var sessionPresetMinutes: Int? = 25
    var sessionCustomMinutes: Int = 25
    var sessionStrictness: FocusStrictness = .flexible
    var sessionMaxBreaks: Int = 2
    var sessionBreakMinutes: Int = 5
    var activeFocusSession: FocusSessionSnapshot?
    var sessionClock: Date = .now
    var sessionErrorMessage: String?
    /// Fixed-width menu bar countdown (`HH:MM:SS`) while a session is active.
    var menuBarCountdownText: String?

    /// Stable template SF Symbol for the menu bar status item (monochrome).
    /// Do not swap symbols — width changes make the menu bar jump.
    static let menuBarSymbolName = "shield.fill"

    @ObservationIgnored private let noticeController = BlockNoticeController()
    @ObservationIgnored private let browserReader = BrowserURLReader()
    @ObservationIgnored private var browserPollTask: Task<Void, Never>?
    /// Debounce: last blocked source URL we already rewrote per browser bundle ID.
    @ObservationIgnored private var lastRewrittenSourceURLByBrowser: [String: String] = [:]
    @ObservationIgnored private var websiteCheckInFlight = false
    @ObservationIgnored private let focus = FocusSessionMacController.shared
    @ObservationIgnored private var sessionTickTask: Task<Void, Never>?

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

    var hasBlockTargets: Bool {
        viewModel.blocklist.hasSelectedApps || viewModel.blocklist.hasSelectedWebsites
    }

    var isFocusSessionActive: Bool {
        activeFocusSession?.isActive == true
    }

    /// Schedule window OR active focusing session should block.
    var isBlockedNowIncludingSession: Bool {
        if focus.shouldEnforceSessionBlocks { return true }
        if isFocusSessionActive, activeFocusSession?.phase == .onBreak { return false }
        return viewModel.isBlockedNow()
    }

    func start() {
        viewModel.authorizationOK = true
        viewModel.start()
        focus.onChange { [weak self] in
            self?.refreshFocusSession()
            self?.recheckForeground()
        }
        refreshFocusSession()
        startBrowserPolling()
        startSessionTicker()
        recheckForeground()
    }

    func stop() {
        browserPollTask?.cancel()
        browserPollTask = nil
        sessionTickTask?.cancel()
        sessionTickTask = nil
        viewModel.stop()
        noticeController.hide()
    }

    func refreshFocusSession() {
        activeFocusSession = focus.refresh()
        sessionClock = .now
        let nextCountdown = focus.menuBarCountdown(now: sessionClock)
        // Equality-gated so Observation does not churn the MenuBarExtra label.
        if nextCountdown != menuBarCountdownText {
            menuBarCountdownText = nextCountdown
        }
    }

    func startFocusSession() {
        sessionErrorMessage = nil
        let minutes = sessionPresetMinutes ?? sessionCustomMinutes
        let config = FocusSessionConfig(
            plannedDurationSeconds: max(1, minutes) * 60,
            strictness: sessionStrictness,
            maxBreaks: sessionMaxBreaks,
            breakDurationSeconds: sessionBreakMinutes * 60
        )
        do {
            try focus.start(config: config)
            refreshFocusSession()
            recheckForeground()
        } catch {
            sessionErrorMessage = "Couldn’t start the session."
        }
    }

    func startQuickSession(minutes: Int = 25) {
        sessionPresetMinutes = minutes
        sessionCustomMinutes = minutes
        sessionStrictness = .flexible
        startFocusSession()
    }

    func takeFocusBreak() {
        do {
            try focus.takeBreak()
            refreshFocusSession()
            recheckForeground()
        } catch {
            sessionErrorMessage = "No breaks left for this session."
        }
    }

    func endFocusFlexible() {
        do {
            try focus.endFlexible()
            refreshFocusSession()
            recheckForeground()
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
            try focus.confirmDeliberate(phrase: phrase)
            refreshFocusSession()
            recheckForeground()
        } catch FocusSessionError.confirmationPhraseMismatch {
            sessionErrorMessage = "Phrase didn’t match. Type “end focus”."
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
                self.refreshFocusSession()
            }
        }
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

    func addDraftWebsite() {
        let raw = draftWebsite
        if viewModel.addWebsite(raw) {
            draftWebsite = ""
            websiteValidationMessage = nil
            recheckForeground()
        } else if BlockedDomain.normalize(raw) == nil {
            websiteValidationMessage = "Enter a valid domain such as reddit.com."
        } else {
            websiteValidationMessage = "That site is already on the list."
        }
    }

    func removeWebsite(_ domain: String) {
        viewModel.removeWebsite(domain)
        recheckForeground()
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

    func openAutomationSettings() {
        BrowserAutomationSettings.openAutomationPrivacyPane()
    }

    func retryBrowserAutomation() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.browserReader.clearAllDenied()
            self.setDeniedBrowserNames([])
            self.lastRewrittenSourceURLByBrowser.removeAll()
            self.recheckForeground()
        }
    }

    func recheckForeground() {
        // Snapshot frontmost app identifiers before deciding.
        let front = NSWorkspace.shared.frontmostApplication
        let bundleID = front?.bundleIdentifier
        let localizedName = front?.localizedName
        handleForegroundApp(bundleID: bundleID, localizedName: localizedName)
    }

    func handleForegroundApp(bundleID: String?, localizedName: String?) {
        guard isBlockedNowIncludingSession,
              let bundleID,
              bundleID != AppConstants.macBundleID
        else {
            dismissNotice()
            return
        }

        // Blocked apps: redirect focus to the notice (website browsers are handled below).
        let isBlockedApp = viewModel.blocklist.appTokens.contains(Data(bundleID.utf8))
        let isBrowser = BrowserURLReader.Browser.from(bundleID: bundleID) != nil

        if isBlockedApp, !isBrowser {
            presentAppBlock(for: localizedName ?? bundleID, bundleID: bundleID)
            return
        }

        // If a browser itself is on the app blocklist, still treat it as an app block.
        if isBlockedApp, isBrowser {
            presentAppBlock(for: localizedName ?? bundleID, bundleID: bundleID)
            return
        }

        // Website check for supported browsers — never steal focus.
        guard isBrowser else {
            dismissNotice()
            return
        }
        guard viewModel.blocklist.hasSelectedWebsites else {
            dismissNotice()
            return
        }

        checkAndRewriteWebsiteTab(bundleID: bundleID)
    }

    private func checkAndRewriteWebsiteTab(bundleID: String) {
        guard !websiteCheckInFlight else { return }
        websiteCheckInFlight = true

        let websites = viewModel.blocklist.websites
        let untilText = untilTextNow()

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.websiteCheckInFlight = false }

            let result = await self.browserReader.activeTabURL(bundleID: bundleID)
            let denied = await self.browserReader.deniedBrowserNames()
            self.setDeniedBrowserNames(denied)

            switch result {
            case .success(let urlString):
                let urlSnapshot = urlString

                // Already on our interstitial — leave the browser alone and clear
                // debounce so a later revisit of the blocked site can rewrite again.
                if BlockPage.isBlockPage(urlString: urlSnapshot) {
                    self.lastRewrittenSourceURLByBrowser.removeValue(forKey: bundleID)
                    self.dismissNotice()
                    return
                }

                guard BlockedDomain.matches(urlString: urlSnapshot, blockedDomains: websites) else {
                    // Navigated to a non-blocked site — clear debounce for this browser.
                    self.lastRewrittenSourceURLByBrowser.removeValue(forKey: bundleID)
                    self.dismissNotice()
                    return
                }

                // Debounce: don't thrash if we just rewrote this same source URL.
                if self.lastRewrittenSourceURLByBrowser[bundleID] == urlSnapshot {
                    return
                }

                let host = BlockedDomain.host(fromURLString: urlSnapshot) ?? urlSnapshot
                let calm = self.activeFocusSession.map { AppConstants.calmLine(for: $0.id) }
                let canBreak = self.activeFocusSession.map {
                    FocusSessionEngine().canStartBreak($0, now: self.sessionClock)
                } ?? false
                if self.focus.shouldEnforceSessionBlocks {
                    self.focus.recordBlockAttempt()
                }
                let blockURL = BlockPage.dataURL(
                    blockedHost: host,
                    untilText: untilText,
                    calmLine: calm,
                    showTakeBreak: canBreak
                )
                let nav = await self.browserReader.navigateActiveTab(bundleID: bundleID, to: blockURL)
                let deniedAfter = await self.browserReader.deniedBrowserNames()
                self.setDeniedBrowserNames(deniedAfter)

                switch nav {
                case .success:
                    self.lastRewrittenSourceURLByBrowser[bundleID] = urlSnapshot
                    // Keep the browser frontmost — do not hide or show the focus-stealing notice.
                    self.dismissNotice()
                case .failure(.permissionDenied):
                    // Never fall back to locking the browser.
                    self.dismissNotice()
                case .failure:
                    self.dismissNotice()
                }

            case .failure(.permissionDenied):
                self.dismissNotice()
            case .failure:
                self.dismissNotice()
            }
        }
    }

    private func startBrowserPolling() {
        browserPollTask?.cancel()
        browserPollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.0))
                guard let self else { return }
                // Only poll while a schedule is active and websites are configured.
                guard self.isBlockedNowIncludingSession,
                      self.viewModel.blocklist.hasSelectedWebsites
                else { continue }
                let frontID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
                guard let frontID,
                      BrowserURLReader.Browser.from(bundleID: frontID) != nil
                else { continue }
                // Skip if this browser is also on the app blocklist (app path handles it).
                if self.viewModel.blocklist.appTokens.contains(Data(frontID.utf8)) {
                    continue
                }
                self.checkAndRewriteWebsiteTab(bundleID: frontID)
            }
        }
    }

    private func presentAppBlock(for name: String, bundleID: String) {
        if blockedAppName != name {
            blockedAppName = name
        }
        if !showBlockNotice {
            showBlockNotice = true
        }
        let untilText = untilTextNow()
        if focus.shouldEnforceSessionBlocks {
            focus.recordBlockAttempt()
        }
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            // hide() keeps windows and unsaved documents; it does not force-quit.
            _ = running.hide()
        }
        let canBreak = activeFocusSession.map { FocusSessionEngine().canStartBreak($0, now: sessionClock) } ?? false
        noticeController.show(
            appName: name,
            untilText: untilText,
            calmLine: activeFocusSession.map { AppConstants.calmLine(for: $0.id) },
            canTakeBreak: canBreak,
            onTakeBreak: { [weak self] in
                self?.takeFocusBreak()
            }
        )
    }

    private func dismissNotice() {
        if showBlockNotice {
            showBlockNotice = false
        }
        noticeController.hide()
    }

    private func setDeniedBrowserNames(_ names: [String]) {
        let normalized = names.sorted()
        if normalized != deniedBrowserNames {
            deniedBrowserNames = normalized
        }
    }

    private func untilTextNow() -> String {
        if let session = activeFocusSession, session.isActive {
            return session.countdownLabel(now: sessionClock)
        }
        if case .blocked(let until) = viewModel.status {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return formatter.string(from: until)
        }
        return "later"
    }
}

struct MacAppInfo: Identifiable, Hashable, Sendable {
    var id: String { bundleID }
    let bundleID: String
    let name: String
    let url: URL
}
