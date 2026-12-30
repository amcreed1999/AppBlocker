import SwiftUI
import AppKit

@main
struct AppBlockerMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = MacAppModel()

    var body: some Scene {
        // Icon-only status item with a stable template SF Symbol (fixed width).
        MenuBarExtra {
            MenuBarPopoverView(model: model)
        } label: {
            // Empty title + fixed template glyph — adapts to light/dark menu bars.
            Image(systemName: MacAppModel.menuBarSymbolName)
                .symbolRenderingMode(.monochrome)
                .accessibilityLabel("AppBlocker")
        }
        .menuBarExtraStyle(.window)

        Window("AppBlocker Settings", id: "settings") {
            MacSettingsView(model: model)
                .frame(minWidth: 720, minHeight: 480)
                .onAppear {
                    appDelegate.attach(model: model)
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
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: ForegroundMonitor?
    var model: MacAppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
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
        alert.informativeText = "Quitting ends protection on this Mac. Scheduled blocks will not run until you open AppBlocker again."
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
        model?.recheckForeground()
    }
}
