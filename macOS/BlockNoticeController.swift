import AppKit
import SwiftUI
import AppBlockerCore

/// Floating notice that steals focus from a blocked app without killing it.
@MainActor
final class BlockNoticeController {
    private var panel: NSPanel?

    func show(
        appName: String,
        untilText: String,
        calmLine: String? = nil,
        canTakeBreak: Bool = false,
        onTakeBreak: (() -> Void)? = nil
    ) {
        let root = BlockNoticeView(
            appName: appName,
            untilText: untilText,
            calmLine: calmLine,
            canTakeBreak: canTakeBreak,
            onTakeBreak: { [weak self] in
                onTakeBreak?()
                self?.hide()
            },
            onDismiss: { [weak self] in
                self?.hide()
            }
        )
        let hosting = NSHostingController(
            rootView: root.dsScreen(mood: .blocking)
        )

        let panel = self.panel ?? NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 360),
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
    let calmLine: String?
    let canTakeBreak: Bool
    let onTakeBreak: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: DS.Space.x5) {
            DSStatusOrb(mood: .blocking, size: 88)

            DSBadge("Blocked", variant: .warning)

            Text(appName)
                .font(DS.Typography.title)
                .multilineTextAlignment(.center)

            Text(calmLine ?? "Access returns at \(untilText). Your windows and unsaved work stay open.")
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .multilineTextAlignment(.center)

            Text("Time left: \(untilText)")
                .font(DS.Typography.headline.monospacedDigit())
                .accessibilityLabel("Time left \(untilText)")

            if canTakeBreak {
                DSButton("Take a break", variant: .secondary, action: onTakeBreak)
                    .frame(maxWidth: 220)
                    .accessibilityHint("Lifts blocks for a short break")
            }

            DSButton("OK", variant: .primary, action: onDismiss)
                .frame(maxWidth: 200)
        }
        .padding(DS.Space.x6)
        .frame(width: 360)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(appName) is blocked. Time left \(untilText)")
    }
}
