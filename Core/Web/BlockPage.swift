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
    public static func dataURL(
        blockedHost: String,
        untilText: String,
        calmLine: String? = nil,
        showTakeBreak: Bool = false
    ) -> String {
        let host = htmlEscape(blockedHost)
        let until = htmlEscape(untilText)
        let calm = htmlEscape(calmLine ?? "Distraction can wait.")
        let breakButton: String
        if showTakeBreak {
            let href = "\(AppConstants.urlScheme)://\(AppConstants.takeBreakURLHost)"
            breakButton = """
              <p style="margin-top:1.25rem">
                <a class="break" href="\(href)">Take a break</a>
              </p>
            """
        } else {
            breakButton = ""
        }
        let html = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>Blocked — AppBlocker</title>
          <style>
            :root { color-scheme: dark light; }
            * { box-sizing: border-box; }
            body {
              margin: 0; min-height: 100vh; display: grid; place-items: center;
              font-family: ui-rounded, system-ui, -apple-system, BlinkMacSystemFont, sans-serif;
              background:
                radial-gradient(ellipse 80% 50% at 50% -10%, rgba(245, 185, 66, 0.22), transparent 55%),
                radial-gradient(ellipse 40% 30% at 90% 10%, rgba(115, 219, 192, 0.12), transparent 50%),
                #07080A;
              color: #f5f6f7;
            }
            @media (prefers-color-scheme: light) {
              body {
                background:
                  radial-gradient(ellipse 80% 50% at 50% -10%, rgba(245, 185, 66, 0.18), transparent 55%),
                  #f3f5f7;
                color: #14161a;
              }
              .ring { border-color: rgba(180, 120, 20, 0.55); box-shadow: 0 0 40px rgba(245, 185, 66, 0.25); }
              .orb-core { background: radial-gradient(circle, rgba(245, 185, 66, 0.35), transparent 70%); }
              .card {
                background: rgba(255,255,255,0.72);
                border-color: rgba(0,0,0,0.08);
              }
              .break { background: #14161a; color: #f5f6f7; }
            }
            @media (prefers-reduced-motion: reduce) {
              .ring { animation: none; }
            }
            main { max-width: 26rem; padding: 2rem; text-align: center; }
            .orb {
              width: 7.5rem; height: 7.5rem; margin: 0 auto 1.5rem;
              position: relative; display: grid; place-items: center;
            }
            .ring {
              position: absolute; inset: 0;
              border-radius: 999px;
              border: 3px solid rgba(245, 185, 66, 0.85);
              box-shadow: 0 0 48px rgba(245, 185, 66, 0.35);
              animation: pulse 2.4s ease-in-out infinite;
            }
            .orb-core {
              width: 4.5rem; height: 4.5rem; border-radius: 999px;
              background: radial-gradient(circle, rgba(245, 185, 66, 0.35), transparent 70%);
            }
            @keyframes pulse {
              0%, 100% { transform: scale(1); opacity: 1; }
              50% { transform: scale(1.04); opacity: 0.85; }
            }
            .badge {
              display: inline-block; font-size: 0.72rem; font-weight: 650;
              letter-spacing: 0.06em; text-transform: uppercase;
              padding: 0.3rem 0.75rem; border-radius: 999px;
              color: #f5b942;
              background: rgba(245, 185, 66, 0.14);
              border: 1px solid rgba(245, 185, 66, 0.35);
              margin-bottom: 1rem;
            }
            .card {
              padding: 1.75rem 1.5rem;
              border-radius: 1.35rem;
              background: rgba(20, 22, 26, 0.55);
              border: 1px solid rgba(255,255,255,0.08);
              backdrop-filter: blur(16px);
              -webkit-backdrop-filter: blur(16px);
            }
            h1 {
              font-size: clamp(1.5rem, 4vw, 1.85rem);
              font-weight: 700; letter-spacing: -0.02em;
              margin: 0 0 0.65rem; line-height: 1.15;
            }
            p { margin: 0.45rem 0; line-height: 1.5; opacity: 0.82; font-size: 0.98rem; }
            .host { font-weight: 650; opacity: 1; font-size: 1.05rem; }
            .until strong { color: #f5b942; font-weight: 650; }
            .calm { font-style: italic; opacity: 0.7; }
            .break {
              display: inline-block; text-decoration: none;
              padding: 0.65rem 1.2rem; border-radius: 999px;
              background: #73DBC0; color: #07080A; font-weight: 650;
            }
            .meta { font-size: 0.78rem; opacity: 0.4; margin-top: 1.4rem; }
          </style>
        </head>
        <body data-appblocker="\(marker)">
          <main>
            <div class="orb" aria-hidden="true">
              <div class="ring"></div>
              <div class="orb-core"></div>
            </div>
            <div class="card">
              <div class="badge">Blocked</div>
              <h1>This site is blocked</h1>
              <p class="host">\(host)</p>
              <p class="until"><strong>\(until)</strong> left in this block.</p>
              <p class="calm">\(calm)</p>
              <p>Other tabs stay open. AppBlocker did not quit your browser.</p>
              \(breakButton)
              <p class="meta">\(marker)</p>
            </div>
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
