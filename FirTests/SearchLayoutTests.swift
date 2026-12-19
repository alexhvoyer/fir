import Testing
@testable import Fir

/// Where search shows: the overlay and the sheet must never both take it.
@MainActor @Suite struct SearchLayoutTests {
    @Test func sheetStyleUsesThePanelWithTheBarAtTheBottom() {
        #expect(BrowserView.searchLayout(.newTab(space: nil), style: .sheet, barOnTop: false) == .panel)
        #expect(BrowserView.searchLayout(.edit, style: .sheet, barOnTop: false) == .panel)
    }

    @Test func startPageStyleEditsInTheBar() {
        #expect(BrowserView.searchLayout(.edit, style: .page, barOnTop: false) == .bar)
        // Requests from outside the bar (Command-T, quick actions) open Search Sheet style's search.
        #expect(BrowserView.searchLayout(.newTab(space: "s"), style: .page, barOnTop: false) == .panel)
    }

    @Test func barAtTheTopKeepsTheSheet() {
        for style in NewTabStyle.allCases {
            #expect(BrowserView.searchLayout(.edit, style: style, barOnTop: true) == .sheet)
            #expect(BrowserView.searchLayout(.newTab(space: nil), style: style, barOnTop: true) == .sheet)
        }
    }
}
