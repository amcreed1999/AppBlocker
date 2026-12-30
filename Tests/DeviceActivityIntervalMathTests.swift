import Testing
import Foundation
@testable import AppBlockerCore

@Suite("DeviceActivity interval padding")
struct DeviceActivityIntervalMathTests {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let minimum = DeviceActivityIntervalMath.minimumIntervalSeconds

    @Test("15-minute windows are not padded")
    func exactMinimum() {
        let end = now.addingTimeInterval(TimeInterval(minimum))
        let plan = DeviceActivityIntervalMath.plan(desiredStart: now, desiredEnd: end)
        #expect(!plan.wasPadded)
        #expect(plan.paddingSeconds == 0)
        #expect(plan.scheduledStart == now)
        #expect(plan.scheduledEnd == end)
        #expect(plan.scheduledDurationSeconds == minimum)
    }

    @Test("Longer windows keep their real start")
    func longerThanMinimum() {
        let end = now.addingTimeInterval(TimeInterval(25 * 60))
        let plan = DeviceActivityIntervalMath.plan(desiredStart: now, desiredEnd: end)
        #expect(!plan.wasPadded)
        #expect(plan.scheduledStart == now)
        #expect(plan.scheduledEnd == end)
    }

    @Test("5-minute breaks pad start 10 minutes into the past")
    func fiveMinuteBreak() {
        let breakSeconds = 5 * 60
        let end = now.addingTimeInterval(TimeInterval(breakSeconds))
        let plan = DeviceActivityIntervalMath.planEnding(at: end, now: now)
        #expect(plan.wasPadded)
        #expect(plan.scheduledEnd == end)
        #expect(plan.scheduledDurationSeconds == minimum)
        #expect(plan.paddingSeconds == minimum - breakSeconds)
        #expect(plan.scheduledStart == end.addingTimeInterval(TimeInterval(-minimum)))
        // Logical break still ends at +5m even though the schedule spans 15m.
        #expect(plan.scheduledEnd.timeIntervalSince(now) == TimeInterval(breakSeconds))
    }

    @Test("Custom sessions under 15 minutes pad the same way")
    func shortSession() {
        let plan = DeviceActivityIntervalMath.plan(lasting: 10 * 60, now: now)
        #expect(plan.wasPadded)
        #expect(plan.scheduledEnd == now.addingTimeInterval(10 * 60))
        #expect(plan.scheduledDurationSeconds == minimum)
        #expect(plan.paddingSeconds == 5 * 60)
    }

    @Test("1-minute window pads almost a full minimum")
    func oneMinute() {
        let plan = DeviceActivityIntervalMath.plan(lasting: 60, now: now)
        #expect(plan.wasPadded)
        #expect(plan.scheduledEnd == now.addingTimeInterval(60))
        #expect(plan.scheduledDurationSeconds == minimum)
        #expect(plan.paddingSeconds == minimum - 60)
    }

    @Test("planEnding matches plan(desiredStart:now)")
    func planEndingConvenience() {
        let end = now.addingTimeInterval(5 * 60)
        let a = DeviceActivityIntervalMath.planEnding(at: end, now: now)
        let b = DeviceActivityIntervalMath.plan(desiredStart: now, desiredEnd: end)
        #expect(a == b)
    }

    @Test("Minimum constant is Apple’s 15-minute floor")
    func minimumConstant() {
        #expect(DeviceActivityIntervalMath.minimumIntervalSeconds == 15 * 60)
    }
}

@Suite("Break accounting with short DeviceActivity windows")
struct ShortBreakAccountingTests {
    let engine = FocusSessionEngine()
    let start = Date(timeIntervalSince1970: 1_700_300_000)

    @Test("Break slot is only consumed after a successful logical startBreak")
    func breakSlotAccounting() throws {
        var session = try engine.start(
            config: FocusSessionConfig(
                plannedDurationSeconds: 30 * 60,
                strictness: .flexible,
                maxBreaks: 2,
                breakDurationSeconds: 5 * 60
            ),
            now: start
        )
        #expect(session.breaksUsed == 0)
        #expect(engine.canStartBreak(session, now: start))

        // Simulate “schedule first” success path: compute next, then persist.
        let next = try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(60))
        let plan = DeviceActivityIntervalMath.planEnding(
            at: next.breakEndsAt!,
            now: start.addingTimeInterval(60)
        )
        #expect(plan.wasPadded)
        #expect(plan.scheduledEnd == next.breakEndsAt)
        session = next
        #expect(session.breaksUsed == 1)
        #expect(session.phase == .onBreak)
        #expect(!session.shieldsShouldApply)

        // Locked sessions never expose breaks, matching shield button gating.
        var locked = try engine.start(
            config: FocusSessionConfig.preset(minutes: 25, strictness: .locked),
            now: start
        )
        #expect(!engine.canStartBreak(locked, now: start))
        #expect(throws: FocusSessionError.breaksNotAllowed) {
            try engine.apply(.startBreak, to: locked, now: start.addingTimeInterval(10))
        }
        #expect(locked.breaksUsed == 0)
    }

    @Test("Exhausted breaks stay blocked from further startBreak")
    func exhaustedBreaks() throws {
        var session = try engine.start(
            config: FocusSessionConfig(
                plannedDurationSeconds: 40 * 60,
                maxBreaks: 1,
                breakDurationSeconds: 5 * 60
            ),
            now: start
        )
        session = try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(30))
        session = try engine.apply(.endBreak, to: session, now: start.addingTimeInterval(60))
        #expect(session.breaksUsed == 1)
        #expect(!engine.canStartBreak(session, now: start.addingTimeInterval(90)))
        #expect(throws: FocusSessionError.noBreaksRemaining) {
            try engine.apply(.startBreak, to: session, now: start.addingTimeInterval(90))
        }
    }

    @Test("Error copy distinguishes schedule failure from no breaks left")
    func errorCopy() {
        #expect(FocusSessionError.noBreaksRemaining.userMessage == "No breaks left for this session.")
        #expect(
            FocusSessionError.deviceActivityScheduleFailed.userMessage
                == "Couldn’t schedule Screen Time monitoring. Try again."
        )
        #expect(FocusSessionError.breaksNotAllowed.userMessage.contains("Locked"))
    }
}
