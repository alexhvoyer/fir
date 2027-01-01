import Foundation
import Testing
@testable import Fir

/// What the bar may name a page by.
@MainActor @Suite struct PageAddressTests {
    private let page = URL(string: "https://evil.example/page")!
    private let asked = URL(string: "https://bank.example/")!

    /// Measured: a page arriving while the next load is already asked for reports that one's address.
    @Test func aPageKeepsItsOwnAddressWhileTheNextLoads() {
        #expect(BrowserTab.committedURL(asked, item: page) == page)
        #expect(BrowserTab.committedURL(page, item: page) == page)
        #expect(BrowserTab.committedURL(page, item: nil) == page)
    }

    /// A page with no address adds no item to the list, which still names the page before it.
    @Test func aPageWithNoAddressIsNotNamedAfterTheOneBefore() {
        let blank = URL(string: "about:blank")!
        #expect(BrowserTab.committedURL(blank, item: page) == blank)
        #expect(BrowserTab.committedURL(nil, item: page) == nil)
    }

    @Test func theHostStandsApartFromThePath() {
        let long = PageSheet.shortAddress(URL(string: "https://a.very.long.bank.example/login?next=1"))
        #expect(long.host == "a.very.long.bank.example")
        #expect(long.rest == "/login?next=1")
        #expect(PageSheet.shortAddress(URL(string: "http://localhost:8080/x")).rest == ":8080/x")
        #expect(PageSheet.shortAddress(nil).host.isEmpty)
    }

    @Test func aPageWithNoHostStillHasAName() {
        #expect(URL(string: "data:text/html,hi")!.displayHost == "data:")
        #expect(URL(string: "blob:https://shop.example/1")!.displayHost == "shop.example")
    }
}
