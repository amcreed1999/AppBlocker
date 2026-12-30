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
        let hosting = NSHostingController(
            rootView: root.dsScreen(mood: .blocking)
        )

        let panel = self.panel ?? NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 320),
            styleMask: [.titled, .closable, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "AppBlocker"
        panel.titlebarAppearsTransparent = true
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
        VStack(spacing: DS.Space.x5) {
            DSStatusOrb(mood: .blocking, size: 88)

            DSBadge("Blocked", variant: .warning)

            Text(appName)
                .font(DS.Typography.title)
                .multilineTextAlignment(.center)

            Text("Access returns at \(untilText). Your windows and unsaved work stay open.")
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .multilineTextAlignment(.center)

            DSButton("OK", variant: .primary, action: onDismiss)
                .frame(maxWidth: 200)
        }
        .padding(DS.Space.x6)
        .frame(width: 360)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(appName) is blocked until \(untilText)")
    }
}
