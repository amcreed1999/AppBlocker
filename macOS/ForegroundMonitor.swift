import AppKit
import Foundation

/// Watches frontmost-app changes without Accessibility.
/// Uses NSWorkspace / NotificationCenter target-action observers so Swift 6
/// never has to send a MainActor-isolated `self` into a `@Sendable` closure.
@MainActor
final class ForegroundMonitor: NSObject {
    private let model: MacAppModel
    private var isRunning = false

    init(model: MacAppModel) {
        self.model = model
        super.init()
    }

    func start() {
        stop()
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceCenter.addObserver(
            self,
            selector: #selector(applicationDidActivate(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        workspaceCenter.addObserver(
            self,
            selector: #selector(workspaceDidWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        workspaceCenter.addObserver(
            self,
            selector: #selector(activeSpaceDidChange(_:)),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(systemClockDidChange(_:)),
            name: NSNotification.Name.NSSystemClockDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(systemTimeZoneDidChange(_:)),
            name: NSNotification.Name.NSSystemTimeZoneDidChange,
            object: nil
        )
        isRunning = true
        model.recheckForeground()
    }

    func stop() {
        guard isRunning else { return }
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        isRunning = false
    }

    // MARK: - ObjC entry points (nonisolated) → snapshot → MainActor

    @objc nonisolated private func applicationDidActivate(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        // Snapshot only Sendable strings before hopping actors.
        let bundleID: String? = app?.bundleIdentifier
        let name: String? = app?.localizedName
        Task { @MainActor [weak self, bundleID, name] in
            self?.model.handleForegroundApp(bundleID: bundleID, localizedName: name)
        }
    }

    @objc nonisolated private func workspaceDidWake(_ notification: Notification) {
        _ = notification
        Task { @MainActor [weak self] in
            self?.model.viewModel.refreshStatus()
            self?.model.recheckForeground()
        }
    }

    @objc nonisolated private func activeSpaceDidChange(_ notification: Notification) {
        _ = notification
        Task { @MainActor [weak self] in
            self?.model.recheckForeground()
        }
    }

    @objc nonisolated private func systemClockDidChange(_ notification: Notification) {
        _ = notification
        Task { @MainActor [weak self] in
            self?.model.viewModel.refreshStatus()
            self?.model.recheckForeground()
        }
    }

    @objc nonisolated private func systemTimeZoneDidChange(_ notification: Notification) {
        _ = notification
        Task { @MainActor [weak self] in
            self?.model.viewModel.refreshStatus()
            self?.model.recheckForeground()
        }
    }
}
