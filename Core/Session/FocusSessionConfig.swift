import Foundation

/// User-chosen parameters for starting a focus session.
public struct FocusSessionConfig: Codable, Sendable, Equatable {
    public var plannedDurationSeconds: Int
    public var strictness: FocusStrictness
    /// Maximum number of breaks allowed (ignored when strictness disallows breaks).
    public var maxBreaks: Int
    /// Length of each break in seconds.
    public var breakDurationSeconds: Int
    /// When true, enforce the full current blocklist (apps + websites).
    public var useAllBlocklistTargets: Bool

    public init(
        plannedDurationSeconds: Int,
        strictness: FocusStrictness = .flexible,
        maxBreaks: Int = 2,
        breakDurationSeconds: Int = 5 * 60,
        useAllBlocklistTargets: Bool = true
    ) {
        self.plannedDurationSeconds = plannedDurationSeconds
        self.strictness = strictness
        self.maxBreaks = max(0, maxBreaks)
        self.breakDurationSeconds = max(60, breakDurationSeconds)
        self.useAllBlocklistTargets = useAllBlocklistTargets
    }

    public static let presetMinutes: [Int] = [25, 50, 90]

    public static func preset(minutes: Int, strictness: FocusStrictness = .flexible) -> FocusSessionConfig {
        FocusSessionConfig(
            plannedDurationSeconds: minutes * 60,
            strictness: strictness
        )
    }

    public var effectiveMaxBreaks: Int {
        strictness.allowsBreaks ? maxBreaks : 0
    }
}
