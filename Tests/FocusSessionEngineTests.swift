import Testing
import Foundation
@testable import AppBlockerCore

@Suite("Focus session state machine")
struct FocusSessionEngineTests {
    let engine = FocusSessionEngine()
    let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Starts in focusing with planned end")
    func startSession() throws {
        let config = FocusSessionConfig.preset(minutes: 25)
        let session = try engine.start(config: config, now: start)
        #expect(session.phase == .focusing)
        #expect(session.config.plannedDurationSeconds == 25 * 60)
        #expect(session.plannedEndAt == start.addingTimeInterval(25 * 60))
        #expect(session.breaksUsed == 0)
        #expect(session.shieldsShouldApply)
        #expect(engine.remainingFocusSeconds(session, now: start) == 25 * 60)
        #expect(engine.progress(session, now: start) == 0)
    }

    @Test("Rejects too-short durations")
    func invalidDuration() {
        let config = FocusSessionConfig(plannedDurationSeconds: 30)
        #expect(throws: FocusSessionError.invalidDuration) {
            try engine.start(config: config, now: start)
        }
    }

    @Test("Flexible end finishes early")
    func flexibleEnd() throws {
        var session = try engine.start(
            config: FocusSessionConfig.preset(minutes: 25, strictness: .flexible),
            now: start
        )
        session = try engine.apply(.endFlexible, to: session, now: start.addingTimeInterval(60))
        #expect(session.phase == .endedEarly)
        #expect(session.endedAt == start.addingTimeInterval(60))
        #expect(!session.isActive)
    }

    @Test("Locked rejects early end and breaks")
    func lockedRules() throws {
        var session = try engine.start(
            config: FocusSessionConfig.preset(minutes: 25, strictness: .locked),
            now: start
        )
        #expect(session.config.effectiveMaxBreaks == 0)
        #expect(throws: FocusSessionError.earlyEndNotAllowed) {
            try engine.apply(.endFlexible, to: session, now: start.addingTimeInterval(10))
        }
        #expect(throws: FocusSessionError.breaksNotAllowed) {
            try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(10))
        }
        #expect(!engine.canStartBreak(session, now: start))
        session = try engine.apply(.tick, to: session, now: start.addingTimeInterval(25 * 60))
        #expect(session.phase == .completed)
    }

    @Test("Deliberate requires wait then matching phrase")
    func deliberateEnd() throws {
        var session = try engine.start(
            config: FocusSessionConfig.preset(minutes: 50, strictness: .deliberate),
            now: start
        )
        #expect(throws: FocusSessionError.earlyEndWaitRequired) {
            try engine.apply(.confirmEarlyEnd(phrase: "end focus"), to: session, now: start)
        }

        session = try engine.apply(.beginEarlyEndWait, to: session, now: start.addingTimeInterval(5))
        #expect(engine.earlyEndWaitRemaining(session, now: start.addingTimeInterval(5)) == 10)

        #expect(throws: FocusSessionError.earlyEndWaitIncomplete) {
            try engine.apply(
                .confirmEarlyEnd(phrase: "end focus"),
                to: session,
                now: start.addingTimeInterval(10)
            )
        }

        #expect(throws: FocusSessionError.confirmationPhraseMismatch) {
            try engine.apply(
                .confirmEarlyEnd(phrase: "quit"),
                to: session,
                now: start.addingTimeInterval(20)
            )
        }

        session = try engine.apply(
            .confirmEarlyEnd(phrase: "  End Focus "),
            to: session,
            now: start.addingTimeInterval(20)
        )
        #expect(session.phase == .endedEarly)
    }

    @Test("Break accounting and auto-resume")
    func breaks() throws {
        var session = try engine.start(
            config: FocusSessionConfig(
                plannedDurationSeconds: 30 * 60,
                strictness: .flexible,
                maxBreaks: 2,
                breakDurationSeconds: 5 * 60
            ),
            now: start
        )

        session = try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(120))
        #expect(session.phase == .onBreak)
        #expect(session.breaksUsed == 1)
        #expect(!session.shieldsShouldApply)
        #expect(engine.remainingBreakSeconds(session, now: start.addingTimeInterval(120)) == 5 * 60)
        #expect(!engine.canStartBreak(session, now: start.addingTimeInterval(120)))

        // Mid-break tick keeps onBreak.
        session = try engine.apply(.tick, to: session, now: start.addingTimeInterval(120 + 60))
        #expect(session.phase == .onBreak)

        // Break expires → focusing again.
        session = try engine.apply(.tick, to: session, now: start.addingTimeInterval(120 + 5 * 60))
        #expect(session.phase == .focusing)
        #expect(session.shieldsShouldApply)

        session = try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(400))
        #expect(session.breaksUsed == 2)
        session = try engine.apply(.endBreak, to: session, now: start.addingTimeInterval(401))
        #expect(session.phase == .focusing)

        #expect(throws: FocusSessionError.noBreaksRemaining) {
            try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(402))
        }

        // Explicit endBreak path on a fresh session.
        var second = try engine.start(
            config: FocusSessionConfig(
                plannedDurationSeconds: 20 * 60,
                maxBreaks: 1,
                breakDurationSeconds: 60
            ),
            now: start
        )
        second = try engine.apply(.startBreak, to: second, now: start.addingTimeInterval(30))
        second = try engine.apply(.endBreak, to: second, now: start.addingTimeInterval(45))
        #expect(second.phase == .focusing)
    }

    @Test("Completes when planned end arrives during a break")
    func completeDuringBreak() throws {
        var session = try engine.start(
            config: FocusSessionConfig(
                plannedDurationSeconds: 10 * 60,
                maxBreaks: 1,
                breakDurationSeconds: 5 * 60
            ),
            now: start
        )
        session = try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(8 * 60))
        session = try engine.apply(.tick, to: session, now: start.addingTimeInterval(10 * 60))
        #expect(session.phase == .completed)
    }

    @Test("Records block attempts while active")
    func blockAttempts() throws {
        var session = try engine.start(config: .preset(minutes: 25), now: start)
        session = try engine.apply(.recordBlockAttempt, to: session, now: start.addingTimeInterval(1))
        session = try engine.apply(.recordBlockAttempt, to: session, now: start.addingTimeInterval(2))
        #expect(session.blockAttemptCount == 2)
    }

    @Test("Menu bar countdown is fixed width")
    func menuBarWidth() throws {
        let session = try engine.start(config: .preset(minutes: 25), now: start)
        let label = session.menuBarCountdown(now: start, engine: engine)
        #expect(label.count == 8)
        #expect(label == "00:25:00")
        let mid = session.menuBarCountdown(now: start.addingTimeInterval(65), engine: engine)
        #expect(mid == "00:23:55")
    }

    @Test("History entry captures completion fields")
    func historyEntry() throws {
        var session = try engine.start(
            config: FocusSessionConfig.preset(minutes: 25, strictness: .deliberate),
            now: start
        )
        session = try engine.apply(.recordBlockAttempt, to: session, now: start.addingTimeInterval(5))
        session = try engine.apply(.tick, to: session, now: start.addingTimeInterval(25 * 60))
        let entry = SessionHistoryEntry(from: session, engine: engine, now: session.endedAt!)
        #expect(entry.completedAsPlanned)
        #expect(!entry.endedEarly)
        #expect(entry.strictness == .deliberate)
        #expect(entry.blockAttemptCount == 1)
        #expect(entry.schemaVersion == SessionHistoryEntry.currentSchemaVersion)
        #expect(entry.plannedDurationSeconds == 25 * 60)
    }
}

@Suite("Focus session persistence")
struct FocusSessionStoreTests {
    @Test("Active session round-trips and archives on finish")
    func persistAndArchive() throws {
        let suite = "AppBlocker.focus.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer {
            defaults.removePersistentDomain(forName: suite)
        }
        let store = FocusSessionStore(defaults: defaults)
        let engine = FocusSessionEngine()
        let start = Date(timeIntervalSince1970: 1_700_100_000)

        let session = try engine.start(config: .preset(minutes: 25), now: start)
        store.replaceActive(session)
        let loaded = store.loadActive()
        #expect(loaded?.id == session.id)
        #expect(loaded?.phase == .focusing)

        let finished = try engine.apply(
            .tick,
            to: loaded!,
            now: start.addingTimeInterval(25 * 60)
        )
        store.archiveFinished(finished, now: finished.endedAt!)
        #expect(store.loadActive() == nil)
        let history = store.loadHistory()
        #expect(history.count == 1)
        #expect(history[0].completedAsPlanned)
    }

    @Test("reconcileAndPersist completes overdue sessions")
    func reconcilePersists() throws {
        let suite = "AppBlocker.focus.reconcile.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = FocusSessionStore(defaults: defaults)
        let engine = FocusSessionEngine()
        let start = Date(timeIntervalSince1970: 1_700_200_000)
        let session = try engine.start(config: .preset(minutes: 25), now: start)
        store.replaceActive(session)

        let active = store.reconcileAndPersist(now: start.addingTimeInterval(25 * 60 + 1))
        #expect(active == nil)
        #expect(store.loadHistory().count == 1)
    }
}
