import Foundation

/// Normalisation and matching for typed website block rules.
///
/// Matching is host-based: a blocked domain matches itself and any subdomain
/// (`reddit.com` matches `www.reddit.com` and `old.reddit.com`, but not
/// `notreddit.com`).
public enum BlockedDomain: Sendable {
    /// Lowercase host with scheme/`www.`/path/query/port stripped.
    /// Returns `nil` for empty or structurally invalid input.
    public static func normalize(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        // If the user pasted a full URL without a scheme, URL parsing can treat
        // the first path segment as the host — prepend a scheme when missing.
        if text.range(of: "://") == nil {
            text = "https://\(text)"
        }

        guard var components = URLComponents(string: text) else { return nil }
        // Drop credentials, path, query, fragment, and port — only the host matters.
        components.user = nil
        components.password = nil
        components.path = ""
        components.query = nil
        components.fragment = nil
        components.port = nil

        guard var host = components.host?.lowercased(), !host.isEmpty else {
            return nil
        }

        while host.hasPrefix("www.") {
            host.removeFirst(4)
        }
        while host.hasSuffix(".") {
            host.removeLast()
        }

        guard isPlausibleHost(host) else { return nil }
        return host
    }

    /// Extract a normalised host from a URL or URL string, if possible.
    public static func host(fromURLString urlString: String) -> String? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let host = URL(string: trimmed)?.host {
            return normalize(host)
        }
        return normalize(trimmed)
    }

    /// True when `urlString`'s host equals or is a subdomain of any blocked domain.
    public static func matches(urlString: String, blockedDomains: [String]) -> Bool {
        guard let host = host(fromURLString: urlString) else { return false }
        return matches(host: host, blockedDomains: blockedDomains)
    }

    /// `host` must already be normalised (lowercase, no `www.`).
    public static func matches(host: String, blockedDomains: [String]) -> Bool {
        let normalisedHost = host.lowercased()
        for raw in blockedDomains {
            guard let domain = normalize(raw) else { continue }
            if normalisedHost == domain { return true }
            // Require a dot boundary so `reddit.com` does not match `notreddit.com`.
            if normalisedHost.hasSuffix("." + domain) { return true }
        }
        return false
    }

    /// Insert `raw` into `domains` after normalisation; no-op / false on invalid or duplicate.
    @discardableResult
    public static func insert(_ raw: String, into domains: inout [String]) -> Bool {
        guard let normalised = normalize(raw) else { return false }
        guard !domains.contains(normalised) else { return false }
        domains.append(normalised)
        domains.sort()
        return true
    }

    private static func isPlausibleHost(_ host: String) -> Bool {
        // Reject spaces and path leftovers.
        if host.contains(" ") || host.contains("/") { return false }
        // Require at least one dot (e.g. example.com). Pure TLDs / localhost are out of scope.
        guard host.contains(".") else { return false }
        let labels = host.split(separator: ".")
        guard labels.count >= 2 else { return false }
        // Each label: alphanumerics and hyphens, not empty, no leading/trailing hyphen.
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        for label in labels {
            if label.isEmpty || label.hasPrefix("-") || label.hasSuffix("-") { return false }
            if label.unicodeScalars.contains(where: { !allowed.contains($0) }) { return false }
        }
        return true
    }
}
