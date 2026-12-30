import Foundation

public enum FocusSessionAction: Sendable, Equatable {
    case startBreak
    case endBreak
    case beginEarlyEndWait
    case cancelEarlyEndWait
    case confirmEarlyEnd(phrase: String)
    case endFlexible
    case recordBlockAttempt
    /// Advance clocks (break expiry, planned end).
    case tick
}

public enum FocusSessionError: Error, Sendable, Equatable {
    case noActiveSession
    case sessionAlreadyActive
    case breaksNotAllowed
    case noBreaksRemaining
    case alreadyOnBreak
    case notOnBreak
    case earlyEndNotAllowed
    case earlyEndWaitRequired
    case earlyEndWaitIncomplete
    case confirmationPhraseMismatch
    case invalidDuration
    /// DeviceActivityCenter rejected the schedule (or registration failed).
    case deviceActivityScheduleFailed

    /// Short copy suitable for in-app banners.
    public var userMessage: String {
        switch self {
        case .noActiveSession:
            return "No focus session is running."
        case .sessionAlreadyActive:
            return "A focus session is already running."
        case .breaksNotAllowed:
            return "Breaks aren’t available in Locked mode."
        case .noBreaksRemaining:
            return "No breaks left for this session."
        case .alreadyOnBreak:
            return "You’re already on a break."
        case .notOnBreak:
            return "You’re not on a break."
        case .earlyEndNotAllowed:
            return "This session can’t end early."
        case .earlyEndWaitRequired:
            return "Wait, then confirm to end early."
        case .earlyEndWaitIncomplete:
            return "Wait for the countdown to finish."
        case .confirmationPhraseMismatch:
            return "Phrase didn’t match. Type “end focus”."
        case .invalidDuration:
            return "Choose a session of at least one minute."
        case .deviceActivityScheduleFailed:
            return "Couldn’t schedule Screen Time monitoring. Try again."
        }
    }
}

/// Pure state machine for focus sessions. Platform code persists snapshots and applies shields.
public struct FocusSessionEngine: Sendable {
    public init() {}

    public func start(config: FocusSessionConfig, now: Date = .now) throws -> FocusSessionSnapshot {
        guard config.plannedDurationSeconds >= 60 else {
            throw FocusSessionError.invalidDuration
        }
        var normalized = config
        if !config.strictness.allowsBreaks {
            normalized.maxBreaks = 0
        }
        return FocusSessionSnapshot(
            config: normalized,
            phase: .focusing,
            startedAt: now,
            plannedEndAt: now.addingTimeInterval(TimeInterval(normalized.plannedDurationSeconds)),
            focusingSegmentStartedAt: now
        )
    }

    public func apply(
        _ action: FocusSessionAction,
        to session: FocusSessionSnapshot,
        now: Date = .now
    ) throws -> FocusSessionSnapshot {
        var next = reconcile(session, now: now)

        switch action {
        case .tick:
            return next

        case .startBreak:
            guard next.isActive else { throw FocusSessionError.noActiveSession }
            guard next.config.strictness.allowsBreaks else { throw FocusSessionError.breaksNotAllowed }
            guard next.phase == .focusing else { throw FocusSessionError.alreadyOnBreak }
            guard next.breaksUsed < next.config.effectiveMaxBreaks else {
                throw FocusSessionError.noBreaksRemaining
            }
            next = accumulateFocus(next, until: now)
            next.phase = .onBreak
            next.breaksUsed += 1
            next.breakEndsAt = now.addingTimeInterval(TimeInterval(next.config.breakDurationSeconds))
            next.focusingSegmentStartedAt = nil
            next.earlyEndWaitStartedAt = nil
            return next

        case .endBreak:
            guard next.phase == .onBreak else { throw FocusSessionError.notOnBreak }
            if let end = next.endedAt ?? (next.plannedEndAt <= now ? now : nil), next.plannedEndAt <= now {
                return finish(next, phase: .completed, at: end)
            }
            next.phase = .focusing
            next.breakEndsAt = nil
            next.focusingSegmentStartedAt = now
            return next

        case .beginEarlyEndWait:
            guard next.isActive else { throw FocusSessionError.noActiveSession }
            guard next.config.strictness.allowsEarlyEnd else { throw FocusSessionError.earlyEndNotAllowed }
            guard next.config.strictness == .deliberate else {
                // Flexible ends immediately via `.endFlexible`.
                throw FocusSessionError.earlyEndWaitRequired
            }
            next.earlyEndWaitStartedAt = now
            return next

        case .cancelEarlyEndWait:
            next.earlyEndWaitStartedAt = nil
            return next

        case .confirmEarlyEnd(let phrase):
            guard next.isActive else { throw FocusSessionError.noActiveSession }
            guard next.config.strictness.allowsEarlyEnd else { throw FocusSessionError.earlyEndNotAllowed }
            switch next.config.strictness {
            case .locked:
                throw FocusSessionError.earlyEndNotAllowed
            case .flexible:
                return finish(next, phase: .endedEarly, at: now)
            case .deliberate:
                guard let waitStart = next.earlyEndWaitStartedAt else {
                    throw FocusSessionError.earlyEndWaitRequired
                }
                let waited = now.timeIntervalSince(waitStart)
                guard waited >= Double(next.config.strictness.earlyEndWaitSeconds) else {
                    throw FocusSessionError.earlyEndWaitIncomplete
                }
                let expected = next.config.strictness.confirmationPhrase ?? ""
                guard phrase.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == expected else {
                    throw FocusSessionError.confirmationPhraseMismatch
                }
                return finish(next, phase: .endedEarly, at: now)
            }

        case .endFlexible:
            guard next.isActive else { throw FocusSessionError.noActiveSession }
            guard next.config.strictness == .flexible else {
                throw FocusSessionError.earlyEndNotAllowed
            }
            return finish(next, phase: .endedEarly, at: now)

        case .recordBlockAttempt:
            guard next.isActive else { throw FocusSessionError.noActiveSession }
            next.blockAttemptCount += 1
            return next
        }
    }

    /// Remaining focus time until the planned end (excludes active break time still running).
    public func remainingFocusSeconds(_ session: FocusSessionSnapshot, now: Date = .now) -> Int {
        let live = reconcile(session, now: now)
        guard live.isActive else { return 0 }
        return max(0, Int(live.plannedEndAt.timeIntervalSince(now).rounded(.down)))
    }

    /// Progress 0…1 through the planned duration.
    public func progress(_ session: FocusSessionSnapshot, now: Date = .now) -> Double {
        let total = Double(max(1, session.config.plannedDurationSeconds))
        let elapsed = total - Double(remainingFocusSeconds(session, now: now))
        return min(1, max(0, elapsed / total))
    }

    public func remainingBreakSeconds(_ session: FocusSessionSnapshot, now: Date = .now) -> Int {
        guard session.phase == .onBreak, let end = session.breakEndsAt else { return 0 }
        return max(0, Int(end.timeIntervalSince(now).rounded(.down)))
    }

    public func canStartBreak(_ session: FocusSessionSnapshot, now: Date = .now) -> Bool {
        let live = reconcile(session, now: now)
        return live.phase == .focusing
            && live.config.strictness.allowsBreaks
            && live.breaksUsed < live.config.effectiveMaxBreaks
    }

    public func earlyEndWaitRemaining(_ session: FocusSessionSnapshot, now: Date = .now) -> Int? {
        guard session.config.strictness == .deliberate,
              let start = session.earlyEndWaitStartedAt
        else { return nil }
        let needed = session.config.strictness.earlyEndWaitSeconds
        let elapsed = Int(now.timeIntervalSince(start).rounded(.down))
        return max(0, needed - elapsed)
    }

    public func focusedSecondsAccumulated(_ session: FocusSessionSnapshot, now: Date = .now) -> Int {
        var total = session.focusedSecondsBeforeSegment
        if session.phase == .focusing, let start = session.focusingSegmentStartedAt {
            total += max(0, Int(now.timeIntervalSince(start).rounded(.down)))
        }
        return total
    }

    // MARK: - Private

    /// Apply automatic transitions (break over, session complete).
    public func reconcile(_ session: FocusSessionSnapshot, now: Date = .now) -> FocusSessionSnapshot {
        var next = session
        guard next.isActive else { return next }

        if next.phase == .onBreak, let breakEnd = next.breakEndsAt, now >= breakEnd {
            next.phase = .focusing
            next.breakEndsAt = nil
            next.focusingSegmentStartedAt = breakEnd
        }

        if now >= next.plannedEndAt {
            let endAt = max(next.plannedEndAt, next.endedAt ?? next.plannedEndAt)
            return finish(next, phase: .completed, at: endAt)
        }
        return next
    }

    private func accumulateFocus(_ session: FocusSessionSnapshot, until now: Date) -> FocusSessionSnapshot {
        var next = session
        if let start = next.focusingSegmentStartedAt {
            next.focusedSecondsBeforeSegment += max(0, Int(now.timeIntervalSince(start).rounded(.down)))
        }
        next.focusingSegmentStartedAt = nil
        return next
    }

    private func finish(
        _ session: FocusSessionSnapshot,
        phase: FocusPhase,
        at date: Date
    ) -> FocusSessionSnapshot {
        var next = accumulateFocus(session, until: date)
        next.phase = phase
        next.endedAt = date
        next.breakEndsAt = nil
        next.earlyEndWaitStartedAt = nil
        next.focusingSegmentStartedAt = nil
        return next
    }
}

public extension FocusSessionSnapshot {
    /// Menu-bar / orb display: `mm:ss` or `h:mm:ss`.
    func countdownLabel(now: Date = .now, engine: FocusSessionEngine = FocusSessionEngine()) -> String {
        if phase == .onBreak {
            return Self.formatClock(engine.remainingBreakSeconds(self, now: now))
        }
        return Self.formatClock(engine.remainingFocusSeconds(self, now: now))
    }

    /// Fixed-width countdown for the Mac menu bar (`HH:MM:SS`, always 8 characters).
    func menuBarCountdown(now: Date = .now, engine: FocusSessionEngine = FocusSessionEngine()) -> String {
        let seconds: Int
        if phase == .onBreak {
            seconds = engine.remainingBreakSeconds(self, now: now)
        } else {
            seconds = engine.remainingFocusSeconds(self, now: now)
        }
        return Self.formatFixedClock(seconds)
    }

    static func formatClock(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        }
        return String(format: "%02d:%02d", m, sec)
    }

    /// Always `HH:MM:SS` so MenuBarExtra label width stays stable.
    static func formatFixedClock(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        let h = min(99, s / 3600)
        let m = (s % 3600) / 60
        let sec = s % 60
        return String(format: "%02d:%02d:%02d", h, m, sec)
    }
}
