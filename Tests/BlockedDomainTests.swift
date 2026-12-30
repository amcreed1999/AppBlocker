import Testing
@testable import AppBlockerCore

@Suite("Blocked domain normalisation and matching")
struct BlockedDomainTests {
    @Test("Normalises case, scheme, www, path, query, and port")
    func normalisesURLShapes() {
        #expect(BlockedDomain.normalize("Reddit.COM") == "reddit.com")
        #expect(BlockedDomain.normalize("https://www.reddit.com/r/swift") == "reddit.com")
        #expect(BlockedDomain.normalize("http://WWW.Example.com:8080/path?q=1#frag") == "example.com")
        #expect(BlockedDomain.normalize("www.old.reddit.com") == "old.reddit.com")
        #expect(BlockedDomain.normalize("  youtube.com/watch?v=1  ") == "youtube.com")
    }

    @Test("Rejects empty and invalid input")
    func rejectsInvalid() {
        #expect(BlockedDomain.normalize("") == nil)
        #expect(BlockedDomain.normalize("   ") == nil)
        #expect(BlockedDomain.normalize("http://") == nil)
        #expect(BlockedDomain.normalize("not a domain") == nil)
        #expect(BlockedDomain.normalize("localhost") == nil)
        #expect(BlockedDomain.normalize(".com") == nil)
        #expect(BlockedDomain.normalize("-bad.com") == nil)
        #expect(BlockedDomain.normalize("bad-.com") == nil)
    }

    @Test("Matches exact host and subdomains")
    func matchesSubdomains() {
        let blocked = ["reddit.com"]
        #expect(BlockedDomain.matches(urlString: "https://reddit.com/", blockedDomains: blocked))
        #expect(BlockedDomain.matches(urlString: "https://www.reddit.com/r/all", blockedDomains: blocked))
        #expect(BlockedDomain.matches(urlString: "https://old.reddit.com", blockedDomains: blocked))
        #expect(BlockedDomain.matches(urlString: "https://foo.bar.reddit.com/x", blockedDomains: blocked))
    }

    @Test("Does not match lookalike hosts (reddit.com vs notreddit.com)")
    func rejectsLookalikes() {
        let blocked = ["reddit.com"]
        #expect(!BlockedDomain.matches(urlString: "https://notreddit.com", blockedDomains: blocked))
        #expect(!BlockedDomain.matches(urlString: "https://reddit.com.evil.example", blockedDomains: blocked))
        #expect(!BlockedDomain.matches(urlString: "https://myreddit.com", blockedDomains: blocked))
        #expect(!BlockedDomain.matches(host: "notreddit.com", blockedDomains: blocked))
    }

    @Test("Matching is case-insensitive and ignores paths/ports")
    func matchingIgnoresNoise() {
        let blocked = ["YouTube.COM"]
        #expect(BlockedDomain.matches(urlString: "HTTPS://WWW.YOUTUBE.COM:443/watch?v=1", blockedDomains: blocked))
        #expect(!BlockedDomain.matches(urlString: "https://youtu.be/1", blockedDomains: blocked))
    }

    @Test("Insert normalises, dedupes, and sorts")
    func insertBehaviour() {
        var domains: [String] = []
        #expect(BlockedDomain.insert("https://www.Reddit.com/r/x", into: &domains))
        #expect(domains == ["reddit.com"])
        #expect(!BlockedDomain.insert("REDDIT.COM", into: &domains))
        #expect(BlockedDomain.insert("example.com", into: &domains))
        #expect(domains == ["example.com", "reddit.com"])
        #expect(!BlockedDomain.insert("not a domain", into: &domains))
    }
}
