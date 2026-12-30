import SwiftUI
import AppKit
import AppBlockerCore

@main
struct AppBlockerMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = MacAppModel()

    var body: some Scene {
        // Icon-only status item with a stable template SF Symbol (fixed width).
        // During a focus session, append a fixed-width monospaced countdown.
        MenuBarExtra {
            MenuBarPopoverView(model: model)
        } label: {
            MenuBarLabelView(countdown: model.menuBarCountdownText)
        }
        .menuBarExtraStyle(.window)

        Window("AppBlocker Settings", id: "settings") {
            MacSettingsView(model: model)
                .frame(minWidth: 720, minHeight: 480)
                .onAppear {
                    appDelegate.attach(model: model)
                }
                .onOpenURL { url in
                    handleOpenURL(url)
                }
        }
        .defaultSize(width: 820, height: 560)
        .commands {
            CommandGroup(replacing: .appTermination) {
                Button("Quit AppBlocker…") {
                    appDelegate.confirmQuit()
                }
                .keyboardShortcut("q")
            }
        }
    }

    private func handleOpenURL(_ url: URL) {
        guard url.scheme == AppConstants.urlScheme else { return }
        if url.host == AppConstants.takeBreakURLHost {
            model.takeFocusBreak()
        }
    }
}

/// Menu bar label: shield glyph + optional fixed-width `HH:MM:SS` countdown.
struct MenuBarLabelView: View {
    var countdown: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: MacAppModel.menuBarSymbolName)
                .symbolRenderingMode(.monochrome)
            if let countdown {
                // Monospaced + fixed character width keeps the status item from jumping.
                Text(countdown)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(countdown.map { "AppBlocker, \($0) remaining" } ?? "AppBlocker")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: ForegroundMonitor?
    var model: MacAppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == AppConstants.urlScheme else { continue }
            if url.host == AppConstants.takeBreakURLHost {
                model?.takeFocusBreak()
            }
        }
    }

    func attach(model: MacAppModel) {
        // Idempotent: Settings / menu bar may call attach more than once.
        if self.model === model, monitor != nil {
            return
        }
        monitor?.stop()
        self.model = model
        let monitor = ForegroundMonitor(model: model)
        self.monitor = monitor
        monitor.start()
        model.start()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        confirmQuit()
        return .terminateCancel
    }

    func confirmQuit() {
        let alert = NSAlert()
        alert.messageText = "Quit AppBlocker?"
        if model?.isFocusSessionActive == true {
            alert.informativeText = "A focus session is still running. Quitting ends protection and the session on this Mac."
        } else {
            alert.informativeText = "Quitting ends protection on this Mac. Scheduled blocks will not run until you open AppBlocker again."
        }
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Keep Running")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            monitor?.stop()
            model?.stop()
            NSApp.reply(toApplicationShouldTerminate: true)
            NSApp.terminate(nil)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model?.refreshFocusSession()
        model?.recheckForeground()
    }
}
