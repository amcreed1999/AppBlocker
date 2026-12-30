import Foundation

/// One blocklist per device: selected apps, typed websites, and schedules.
public struct Blocklist: Codable, Sendable, Equatable {
    public var name: String
    /// Platform-opaque app tokens (iOS FamilyActivity tokens encoded as Data,
    /// macOS bundle identifiers as UTF-8). Persisted locally only.
    public var appTokens: [Data]
    /// Human-readable labels for UI (bundle names / display names). Parallel to tokens when known.
    public var appDisplayNames: [String]
    /// Normalised typed website hosts (e.g. `reddit.com`). No scheme/`www.`/paths.
    public var websites: [String]
    public var schedules: [ScheduleWindow]

    public init(
        name: String = "Distractions",
        appTokens: [Data] = [],
        appDisplayNames: [String] = [],
        websites: [String] = [],
        schedules: [ScheduleWindow] = []
    ) {
        self.name = name
        self.appTokens = appTokens
        self.appDisplayNames = appDisplayNames
        self.websites = websites
        self.schedules = schedules
    }

    public var hasSelectedApps: Bool {
        !appTokens.isEmpty
    }

    public var hasSelectedWebsites: Bool {
        !websites.isEmpty
    }

    /// True when the list has any apps or typed websites to enforce.
    public var hasBlockTargets: Bool {
        hasSelectedApps || hasSelectedWebsites
    }
}
