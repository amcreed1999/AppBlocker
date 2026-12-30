import Foundation

/// Local block interstitial shown inside a browser tab (Mac website blocking).
///
/// Uses a `data:text/html` URL with a stable marker so the Mac monitor can
/// recognise the page and avoid rewrite loops.
public enum BlockPage: Sendable {
    /// Embedded in every generated page / URL so detection stays reliable.
    public static let marker = "AppBlockerBlockedPage"

    /// True when `urlString` is already our interstitial (do not rewrite again).
    public static func isBlockPage(urlString: String) -> Bool {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.localizedCaseInsensitiveContains(marker) {
            return true
        }
        // file://…/AppBlocker-Block.html style fallback
        if let url = URL(string: trimmed), url.isFileURL {
            return url.lastPathComponent.localizedCaseInsensitiveContains("appblocker-block")
        }
        return false
    }

    /// Build a `data:text/html` URL describing the blocked site and when access returns.
    public static func dataURL(blockedHost: String, untilText: String) -> String {
        let host = htmlEscape(blockedHost)
        let until = htmlEscape(untilText)
        let html = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>Blocked — AppBlocker</title>
          <style>
            :root { color-scheme: light dark; }
            body {
              margin: 0; min-height: 100vh; display: grid; place-items: center;
              font-family: ui-rounded, system-ui, -apple-system, sans-serif;
              background: #f4f4f5; color: #18181b;
            }
            @media (prefers-color-scheme: dark) {
              body { background: #18181b; color: #fafafa; }
            }
            main {
              max-width: 28rem; padding: 2rem; text-align: center;
            }
            .badge {
              display: inline-block; font-size: 0.75rem; font-weight: 600;
              letter-spacing: 0.04em; text-transform: uppercase;
              padding: 0.25rem 0.6rem; border-radius: 999px;
              background: #f59e0b; color: #111;
              margin-bottom: 1rem;
            }
            h1 { font-size: 1.5rem; margin: 0 0 0.75rem; }
            p { margin: 0.4rem 0; line-height: 1.45; opacity: 0.85; }
            .host { font-weight: 600; opacity: 1; }
            .meta { font-size: 0.85rem; opacity: 0.65; margin-top: 1.25rem; }
          </style>
        </head>
        <body data-appblocker="\(marker)">
          <main>
            <div class="badge">Blocked</div>
            <h1>This site is blocked</h1>
            <p class="host">\(host)</p>
            <p>Access returns at <strong>\(until)</strong>.</p>
            <p>Other tabs stay open. AppBlocker did not quit your browser.</p>
            <p class="meta">\(marker)</p>
          </main>
        </body>
        </html>
        """

        var allowed = CharacterSet.urlQueryAllowed
        // data: URLs need the payload percent-encoded; keep alphanumerics.
        allowed = allowed.union(.alphanumerics)
        let encoded = html.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        return "data:text/html;charset=utf-8,\(encoded)"
    }

    private static func htmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
