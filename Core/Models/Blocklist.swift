import Foundation

/// One blocklist per device: selected apps + recurring schedule windows.
public struct Blocklist: Codable, Sendable, Equatable {
    public var name: String
    /// Platform-opaque app tokens (iOS FamilyActivity tokens encoded as Data,
    /// macOS bundle identifiers as UTF-8). Persisted locally only.
    public var appTokens: [Data]
    /// Human-readable labels for UI (bundle names / display names). Parallel to tokens when known.
    public var appDisplayNames: [String]
    public var schedules: [ScheduleWindow]

    public init(
        name: String = "Distractions",
        appTokens: [Data] = [],
        appDisplayNames: [String] = [],
        schedules: [ScheduleWindow] = []
    ) {
        self.name = name
        self.appTokens = appTokens
        self.appDisplayNames = appDisplayNames
        self.schedules = schedules
    }

    public var hasSelectedApps: Bool {
        !appTokens.isEmpty
    }
}
