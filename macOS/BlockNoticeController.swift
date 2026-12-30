import AppKit
import SwiftUI

/// Floating notice that steals focus from a blocked app without killing it.
@MainActor
final class BlockNoticeController {
    private var panel: NSPanel?

    func show(appName: String, untilText: String) {
        let root = BlockNoticeView(appName: appName, untilText: untilText) { [weak self] in
            self?.hide()
        }
        let hosting = NSHostingController(rootView: root.dsScreen())

        let panel = self.panel ?? NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 220),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "AppBlocker"
        panel.contentViewController = hosting
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.panel = panel
    }

    func hide() {
        panel?.orderOut(nil)
    }
}

struct BlockNoticeView: View {
    let appName: String
    let untilText: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            DSBadge("Blocked", variant: .warning)
            Text(appName)
                .font(DS.Typography.title)
            Text("Access returns at \(untilText). Your windows and unsaved work stay open.")
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
            DSButton("OK", variant: .primary, action: onDismiss)
        }
        .padding(DS.Space.x5)
        .frame(width: 340)
    }
}
