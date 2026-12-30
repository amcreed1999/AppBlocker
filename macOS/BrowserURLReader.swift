import Foundation
import AppKit

/// Reads / navigates the frontmost tab of supported browsers via Apple Events.
/// Runs AppleScript off the main actor; callers hop back with String snapshots.
actor BrowserURLReader {
    enum Browser: String, CaseIterable, Sendable {
        case safari
        case chrome
        case arc
        case edge
        case brave

        var bundleID: String {
            switch self {
            case .safari: "com.apple.Safari"
            case .chrome: "com.google.Chrome"
            case .arc: "company.thebrowser.Browser"
            case .edge: "com.microsoft.edgemac"
            case .brave: "com.brave.Browser"
            }
        }

        var displayName: String {
            switch self {
            case .safari: "Safari"
            case .chrome: "Google Chrome"
            case .arc: "Arc"
            case .edge: "Microsoft Edge"
            case .brave: "Brave"
            }
        }

        /// Application name used in AppleScript `tell application "…"`.
        var appleScriptName: String {
            switch self {
            case .safari: "Safari"
            case .chrome: "Google Chrome"
            case .arc: "Arc"
            case .edge: "Microsoft Edge"
            case .brave: "Brave Browser"
            }
        }

        static func from(bundleID: String) -> Browser? {
            allCases.first { $0.bundleID == bundleID }
        }
    }

    enum ReadError: Error, Sendable, Equatable {
        case unsupportedBrowser
        case permissionDenied
        case noResult
        case scriptFailed(String)
    }

    private var deniedBrowsers: Set<Browser> = []

    func deniedBrowserNames() -> [String] {
        deniedBrowsers.map(\.displayName).sorted()
    }

    func clearDenied(_ browser: Browser) {
        deniedBrowsers.remove(browser)
    }

    func clearAllDenied() {
        deniedBrowsers.removeAll()
    }

    /// Returns the active tab URL string, or an error. Never touches AppKit UI.
    func activeTabURL(bundleID: String) -> Result<String, ReadError> {
        guard let browser = Browser.from(bundleID: bundleID) else {
            return .failure(.unsupportedBrowser)
        }
        if deniedBrowsers.contains(browser) {
            return .failure(.permissionDenied)
        }

        let source = readScriptSource(for: browser)
        return runScript(source, browser: browser)
    }

    /// Replace only the front window's active tab URL. Does not open windows,
    /// close tabs, or activate AppBlocker.
    func navigateActiveTab(bundleID: String, to urlString: String) -> Result<Void, ReadError> {
        guard let browser = Browser.from(bundleID: bundleID) else {
            return .failure(.unsupportedBrowser)
        }
        if deniedBrowsers.contains(browser) {
            return .failure(.permissionDenied)
        }

        let escaped = appleScriptEscape(urlString)
        let source = navigateScriptSource(for: browser, escapedURL: escaped)
        let result = runScript(source, browser: browser)
        switch result {
        case .success:
            return .success(())
        case .failure(let error):
            return .failure(error)
        }
    }

    // MARK: - Script execution

    private func runScript(_ source: String, browser: Browser) -> Result<String, ReadError> {
        var errorInfo: NSDictionary?
        // NSAppleScript is not Sendable; keep it local to this actor call.
        let script = NSAppleScript(source: source)
        let output = script?.executeAndReturnError(&errorInfo)

        if let errorInfo {
            let message = (errorInfo[NSAppleScript.errorMessage] as? String) ?? "AppleEvent failed"
            let number = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
            // -1743 = errAEEventNotPermitted (Automation denied)
            // -1728 = errAENoSuchObject (no window / tab — treat as no result)
            if number == -1743 || message.localizedCaseInsensitiveContains("not allowed")
                || message.localizedCaseInsensitiveContains("not authorised")
                || message.localizedCaseInsensitiveContains("not authorized")
            {
                deniedBrowsers.insert(browser)
                return .failure(.permissionDenied)
            }
            if number == -1728 {
                return .failure(.noResult)
            }
            return .failure(.scriptFailed(message))
        }

        let urlString = output?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return .success(urlString)
    }

    private func readScriptSource(for browser: Browser) -> String {
        switch browser {
        case .safari:
            return """
            tell application "Safari"
              if (count of windows) is 0 then return ""
              return URL of current tab of front window
            end tell
            """
        case .chrome, .edge, .brave, .arc:
            return """
            tell application "\(browser.appleScriptName)"
              if (count of windows) is 0 then return ""
              return URL of active tab of front window
            end tell
            """
        }
    }

    private func navigateScriptSource(for browser: Browser, escapedURL: String) -> String {
        switch browser {
        case .safari:
            return """
            tell application "Safari"
              if (count of windows) is 0 then return ""
              set URL of current tab of front window to "\(escapedURL)"
              return URL of current tab of front window
            end tell
            """
        case .chrome, .edge, .brave, .arc:
            return """
            tell application "\(browser.appleScriptName)"
              if (count of windows) is 0 then return ""
              set URL of active tab of front window to "\(escapedURL)"
              return URL of active tab of front window
            end tell
            """
        }
    }

    private func appleScriptEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}

enum BrowserAutomationSettings {
    /// Opens System Settings → Privacy & Security → Automation when possible.
    @MainActor
    static func openAutomationPrivacyPane() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Automation",
        ]
        for raw in candidates {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
            _ = NSWorkspace.shared.open(url)
        }
    }
}
