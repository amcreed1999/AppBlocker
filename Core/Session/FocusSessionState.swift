import Foundation

/// Lifecycle phase of an active (or just-finished) focus session.
public enum FocusPhase: String, Codable, Sendable, Equatable {
    case focusing
    case onBreak
    case completed
    case endedEarly
}

/// Snapshot of a focus session persisted to the App Group.
public struct FocusSessionSnapshot: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var config: FocusSessionConfig
    public var phase: FocusPhase
    public var startedAt: Date
    public var plannedEndAt: Date
    /// Wall-clock end of the current break, if `phase == .onBreak`.
    public var breakEndsAt: Date?
    public var breaksUsed: Int
    /// Seconds of focusing time accumulated before the current segment started.
    public var focusedSecondsBeforeSegment: Int
    /// When the current focusing segment began (nil while on break / finished).
    public var focusingSegmentStartedAt: Date?
    /// Early-end wait started at (deliberate strictness).
    public var earlyEndWaitStartedAt: Date?
    public var blockAttemptCount: Int
    public var endedAt: Date?

    public init(
        id: UUID = UUID(),
        config: FocusSessionConfig,
        phase: FocusPhase = .focusing,
        startedAt: Date,
        plannedEndAt: Date,
        breakEndsAt: Date? = nil,
        breaksUsed: Int = 0,
        focusedSecondsBeforeSegment: Int = 0,
        focusingSegmentStartedAt: Date? = nil,
        earlyEndWaitStartedAt: Date? = nil,
        blockAttemptCount: Int = 0,
        endedAt: Date? = nil
    ) {
        self.id = id
        self.config = config
        self.phase = phase
        self.startedAt = startedAt
        self.plannedEndAt = plannedEndAt
        self.breakEndsAt = breakEndsAt
        self.breaksUsed = breaksUsed
        self.focusedSecondsBeforeSegment = focusedSecondsBeforeSegment
        self.focusingSegmentStartedAt = focusingSegmentStartedAt ?? (phase == .focusing ? startedAt : nil)
        self.earlyEndWaitStartedAt = earlyEndWaitStartedAt
        self.blockAttemptCount = blockAttemptCount
        self.endedAt = endedAt
    }

    public var isActive: Bool {
        phase == .focusing || phase == .onBreak
    }

    public var shieldsShouldApply: Bool {
        phase == .focusing
    }
}
