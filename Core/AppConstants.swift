import Foundation

public enum AppConstants {
    /// App Group used to share the FamilyActivitySelection and schedule
    /// snapshots between the iOS app and DeviceActivityMonitor extension.
    /// Configure the same App Group on both targets in Xcode; do not commit Team IDs.
    public static let appGroupID = "group.com.amcreed.appblocker"

    public static let selectionDefaultsKey = "familyActivitySelection"
    public static let blocklistDefaultsKey = "blocklistJSON"
    public static let deviceActivityName = "appblocker.schedule"

    /// Active focus session JSON (`FocusSessionSnapshot`).
    public static let activeFocusSessionKey = "activeFocusSessionJSON"
    /// Session history JSON (`[SessionHistoryEntry]`).
    public static let sessionHistoryKey = "sessionHistoryJSON"
    /// Wall-clock marker when the active session blob was last written.
    public static let focusSessionUpdatedAtKey = "focusSessionUpdatedAt"

    /// DeviceActivity name for the overall focus session interval.
    public static let focusSessionActivityName = "appblocker.focus.session"
    /// DeviceActivity name for the current break interval (shields lifted).
    public static let focusBreakActivityName = "appblocker.focus.break"

    /// URL scheme used by the shield action / Mac block page to request a break.
    public static let urlScheme = "appblocker"
    public static let takeBreakURLHost = "take-break"
    public static let openSessionURLHost = "session"

    public static let iosBundleID = "com.amcreed.AppBlocker"
    public static let monitorExtensionBundleID = "com.amcreed.AppBlocker.DeviceActivityMonitor"
    public static let shieldConfigurationBundleID = "com.amcreed.AppBlocker.ShieldConfiguration"
    public static let shieldActionBundleID = "com.amcreed.AppBlocker.ShieldAction"
    public static let macBundleID = "com.amcreed.AppBlocker.Mac"

    /// Calm lines shown on the shield / block page (original AppBlocker copy).
    public static let shieldCalmLines: [String] = [
        "Stay with what matters.",
        "This moment is yours to keep.",
        "Distraction can wait.",
        "A little focus goes a long way.",
        "Come back when the timer says so.",
    ]

    /// Pending break request written by ShieldAction / Mac block page.
    public static let pendingFocusBreakRequestKey = "pendingFocusBreakRequest"

    public static func calmLine(for sessionID: UUID) -> String {
        var hasher = Hasher()
        hasher.combine(sessionID)
        let idx = abs(hasher.finalize()) % shieldCalmLines.count
        return shieldCalmLines[idx]
    }
}
