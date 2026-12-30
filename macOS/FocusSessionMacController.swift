import Foundation
import AppKit
import AppBlockerCore

/// Mac-side focus session persistence and timer-driven break / end handling.
/// Survives relaunch via App Group (or a dedicated defaults suite).
@MainActor
final class FocusSessionMacController {
    static let shared = FocusSessionMacController()

    private let engine = FocusSessionEngine()
    private let store: FocusSessionStore
    private(set) var activeSession: FocusSessionSnapshot?
    private var breakTimer: Timer?
    private var endTimer: Timer?
    private var tickHandler: (() -> Void)?

    init(store: FocusSessionStore? = nil) {
        if let store {
            self.store = store
        } else if let defaults = UserDefaults(suiteName: AppConstants.appGroupID) {
            self.store = FocusSessionStore(defaults: defaults)
        } else {
            // Fallback when the App Group isn't provisioned yet on this Mac.
            let suite = UserDefaults(suiteName: "com.amcreed.AppBlocker.Mac.focus") ?? .standard
            self.store = FocusSessionStore(defaults: suite)
        }
    }

    var history: [SessionHistoryEntry] { store.loadHistory() }

    func onChange(_ handler: @escaping () -> Void) {
        tickHandler = handler
    }

    @discardableResult
    func refresh(now: Date = .now) -> FocusSessionSnapshot? {
        activeSession = store.reconcileAndPersist(now: now)
        scheduleTimers()
        return activeSession
    }

    func start(config: FocusSessionConfig, now: Date = .now) throws {
        if let existing = refresh(now: now), existing.isActive {
            throw FocusSessionError.sessionAlreadyActive
        }
        let session = try engine.start(config: config, now: now)
        store.replaceActive(session)
        activeSession = session
        scheduleTimers()
        tickHandler?()
        FocusHaptics.sessionStarted()
    }

    func takeBreak(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.startBreak, to: session, now: now)
        store.replaceActive(session)
        activeSession = session
        scheduleTimers()
        tickHandler?()
        FocusHaptics.breakStarted()
    }

    func endFlexible(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.endFlexible, to: session, now: now)
        finish(session, now: now)
    }

    func beginDeliberateWait(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.beginEarlyEndWait, to: session, now: now)
        store.replaceActive(session)
        activeSession = session
        tickHandler?()
    }

    func cancelDeliberateWait(now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.cancelEarlyEndWait, to: session, now: now)
        store.replaceActive(session)
        activeSession = session
        tickHandler?()
    }

    func confirmDeliberate(phrase: String, now: Date = .now) throws {
        guard var session = refresh(now: now) else { throw FocusSessionError.noActiveSession }
        session = try engine.apply(.confirmEarlyEnd(phrase: phrase), to: session, now: now)
        finish(session, now: now)
    }

    func recordBlockAttempt(now: Date = .now) {
        guard var session = refresh(now: now) else { return }
        if let updated = try? engine.apply(.recordBlockAttempt, to: session, now: now) {
            store.replaceActive(updated)
            activeSession = updated
        }
    }

    /// True when the Mac should enforce blocks for an active focusing session.
    var shouldEnforceSessionBlocks: Bool {
        activeSession?.shieldsShouldApply == true
    }

    var isSessionActive: Bool {
        activeSession?.isActive == true
    }

    func menuBarCountdown(now: Date = .now) -> String? {
        guard let session = activeSession, session.isActive else { return nil }
        return session.menuBarCountdown(now: now, engine: engine)
    }

    // MARK: - Private

    private func finish(_ session: FocusSessionSnapshot, now: Date) {
        store.archiveFinished(session, now: now)
        activeSession = nil
        clearTimers()
        tickHandler?()
        FocusHaptics.sessionEnded()
    }

    private func scheduleTimers() {
        clearTimers()
        guard let session = activeSession, session.isActive else { return }

        if session.phase == .onBreak, let breakEnd = session.breakEndsAt {
            let interval = max(0.05, breakEnd.timeIntervalSinceNow)
            breakTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.handleBreakEnded()
                }
            }
        }

        let endInterval = max(0.05, session.plannedEndAt.timeIntervalSinceNow)
        endTimer = Timer.scheduledTimer(withTimeInterval: endInterval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.handleSessionEnded()
            }
        }
    }

    private func handleBreakEnded() {
        guard var session = store.loadActive(), session.phase == .onBreak else {
            _ = refresh()
            tickHandler?()
            return
        }
        let now = Date()
        if let updated = try? engine.apply(.endBreak, to: session, now: now) {
            if updated.isActive {
                store.replaceActive(updated)
                activeSession = updated
                scheduleTimers()
            } else {
                finish(updated, now: now)
                return
            }
        }
        tickHandler?()
    }

    private func handleSessionEnded() {
        _ = refresh()
        tickHandler?()
    }

    private func clearTimers() {
        breakTimer?.invalidate()
        breakTimer = nil
        endTimer?.invalidate()
        endTimer = nil
    }
}
