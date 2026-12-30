import AppKit
import Foundation

/// Watches frontmost-app changes without Accessibility.
/// Uses NSWorkspace notifications plus wake / clock / space change hooks.
@MainActor
final class ForegroundMonitor {
    private let model: MacAppModel
    private var observers: [NSObjectProtocol] = []

    init(model: MacAppModel) {
        self.model = model
    }

    func start() {
        stop()
        let workspace = NSWorkspace.shared
        let center = workspace.notificationCenter

        let activate = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            // Snapshot string values before any further async work (Swift 6).
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleID: String? = app?.bundleIdentifier
            let name: String? = app?.localizedName
            Task { @MainActor [bundleID, name] in
                self?.model.handleForegroundApp(bundleID: bundleID, localizedName: name)
            }
        }

        let wake = center.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.model.viewModel.refreshStatus()
                self?.model.recheckForeground()
            }
        }

        let sleep = center.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { _ in
            // No-op: we re-evaluate on wake.
        }

        let clock = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSSystemClockDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.model.viewModel.refreshStatus()
                self?.model.recheckForeground()
            }
        }

        let tz = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSSystemTimeZoneDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.model.viewModel.refreshStatus()
                self?.model.recheckForeground()
            }
        }

        let activeSpace = center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.model.recheckForeground()
            }
        }

        observers = [activate, wake, sleep, clock, tz, activeSpace]
        model.recheckForeground()
    }

    func stop() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let defaultCenter = NotificationCenter.default
        for observer in observers {
            workspaceCenter.removeObserver(observer)
            defaultCenter.removeObserver(observer)
        }
        observers.removeAll()
    }
}
