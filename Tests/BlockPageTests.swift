import Testing
@testable import AppBlockerCore

@Suite("Block page URL detection")
struct BlockPageTests {
    @Test("Generated data URL contains the marker and is recognised")
    func generatedIsDetected() {
        let url = BlockPage.dataURL(blockedHost: "linkedin.com", untilText: "12:00")
        #expect(url.hasPrefix("data:text/html"))
        #expect(BlockPage.isBlockPage(urlString: url))
        #expect(url.contains(BlockPage.marker) || url.contains("AppBlocker"))
    }

    @Test("Normal sites are not treated as the block page")
    func normalSitesNotBlockPage() {
        #expect(!BlockPage.isBlockPage(urlString: "https://linkedin.com/feed"))
        #expect(!BlockPage.isBlockPage(urlString: "https://www.reddit.com"))
        #expect(!BlockPage.isBlockPage(urlString: ""))
        #expect(!BlockPage.isBlockPage(urlString: "   "))
    }

    @Test("file:// AppBlocker block pages are recognised")
    func fileURLDetected() {
        #expect(BlockPage.isBlockPage(urlString: "file:///tmp/AppBlocker-Block.html"))
        #expect(!BlockPage.isBlockPage(urlString: "file:///tmp/notes.html"))
    }

    @Test("HTML escaping does not break the data URL")
    func escaping() {
        let url = BlockPage.dataURL(blockedHost: "a&b<c>.com", untilText: "1:00")
        #expect(BlockPage.isBlockPage(urlString: url))
        #expect(!url.contains("<script"))
    }
}
