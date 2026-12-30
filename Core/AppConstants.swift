import Foundation

public enum AppConstants {
    /// App Group used to share the FamilyActivitySelection and schedule
    /// snapshots between the iOS app and DeviceActivityMonitor extension.
    /// Configure the same App Group on both targets in Xcode; do not commit Team IDs.
    public static let appGroupID = "group.com.amcreed.appblocker"

    public static let selectionDefaultsKey = "familyActivitySelection"
    public static let blocklistDefaultsKey = "blocklistJSON"
    public static let deviceActivityName = "appblocker.schedule"

    public static let iosBundleID = "com.amcreed.AppBlocker"
    public static let monitorExtensionBundleID = "com.amcreed.AppBlocker.DeviceActivityMonitor"
    public static let macBundleID = "com.amcreed.AppBlocker.Mac"
}
