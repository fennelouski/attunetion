import Foundation
import Testing
@testable import Attunetion

struct IntentionLinkTests {
    @Test func publicLinkOnlyOpensBlankComposer() {
        #expect(IntentionLink(url: URL(string: "https://attunetion.nathanfennel.com/start.html")!) == .new)
        for url in [
            "http://attunetion.nathanfennel.com/start.html",
            "https://nathanfennel.com/start.html",
            "https://attunetion.nathanfennel.com.evil.example/start.html",
            "https://attunetion.nathanfennel.com@evil.example/start.html",
            "https://evil@attunetion.nathanfennel.com/start.html",
            "https://attunetion.nathanfennel.com:443/start.html",
            "https://attunetion.nathanfennel.com/start.html?text=private",
            "https://attunetion.nathanfennel.com/start.html#private",
            "https://attunetion.nathanfennel.com/start.html/",
            "https://attunetion.nathanfennel.com/%73tart.html",
            "https://attunetion.nathanfennel.com/Start.html",
            "https://attunetion%2enathanfennel.com/start.html",
            "https://attunetion.nathanfennel.com/legal/privacy-policy.html",
            "https://attunetion.nathanfennel.com/support.html",
            "https://attunetion.nathanfennel.com/api/intentions/00000000-0000-0000-0000-000000000001"
        ] { #expect(IntentionLink(url: URL(string: url)!) == nil) }
    }

    @Test func privateWidgetLinksRemainLocal() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        #expect(IntentionLink(url: URL(string: "dailyintentions://new")!) == .new)
        #expect(IntentionLink(url: URL(string: "dailyintentions://intention/\(id.uuidString)")!) == .existing(id))
        #expect(IntentionLink(url: URL(string: "https://attunetion.nathanfennel.com/intention/\(id.uuidString)")!) == nil)
    }
}
