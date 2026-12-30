import Foundation

/// One completed (or abandoned) focus session for local history / future stats.
///
/// Designed so Phase 2 can aggregate Focus Score, streaks, and CSV export
/// without reshaping the on-disk format.
public struct SessionHistoryEntry: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date
    public var plannedDurationSeconds: Int
    public var actualFocusedSeconds: Int
    public var strictness: FocusStrictness
    public var breaksUsed: Int
    public var maxBreaksConfigured: Int
    public var breakDurationSeconds: Int
    public var completedAsPlanned: Bool
    public var endedEarly: Bool
    public var blockAttemptCount: Int
    /// Reserved for Phase 2 tagging (empty for Phase 1).
    public var tags: [String]
    /// Schema version for forward-compatible migrations.
    public var schemaVersion: Int

    public static let currentSchemaVersion = 1

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        plannedDurationSeconds: Int,
        actualFocusedSeconds: Int,
        strictness: FocusStrictness,
        breaksUsed: Int,
        maxBreaksConfigured: Int,
        breakDurationSeconds: Int,
        completedAsPlanned: Bool,
        endedEarly: Bool,
        blockAttemptCount: Int,
        tags: [String] = [],
        schemaVersion: Int = SessionHistoryEntry.currentSchemaVersion
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDurationSeconds = plannedDurationSeconds
        self.actualFocusedSeconds = actualFocusedSeconds
        self.strictness = strictness
        self.breaksUsed = breaksUsed
        self.maxBreaksConfigured = maxBreaksConfigured
        self.breakDurationSeconds = breakDurationSeconds
        self.completedAsPlanned = completedAsPlanned
        self.endedEarly = endedEarly
        self.blockAttemptCount = blockAttemptCount
        self.tags = tags
        self.schemaVersion = schemaVersion
    }

    public init(from session: FocusSessionSnapshot, engine: FocusSessionEngine = FocusSessionEngine(), now: Date = .now) {
        let end = session.endedAt ?? now
        let focused = engine.focusedSecondsAccumulated(session, now: end)
        self.init(
            id: session.id,
            startedAt: session.startedAt,
            endedAt: end,
            plannedDurationSeconds: session.config.plannedDurationSeconds,
            actualFocusedSeconds: focused,
            strictness: session.config.strictness,
            breaksUsed: session.breaksUsed,
            maxBreaksConfigured: session.config.maxBreaks,
            breakDurationSeconds: session.config.breakDurationSeconds,
            completedAsPlanned: session.phase == .completed,
            endedEarly: session.phase == .endedEarly,
            blockAttemptCount: session.blockAttemptCount
        )
    }

    public var durationSeconds: Int {
        max(0, Int(endedAt.timeIntervalSince(startedAt).rounded(.down)))
    }
}
