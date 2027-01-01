import Testing
@testable import Fir

/// What the Settings search finds, and what it keeps out.
@MainActor @Suite struct SettingsIndexTests {
    private let signedOut = SettingsIndex.Context(signedIn: false, sideColumn: false, blocksAds: true)
    private let signedIn = SettingsIndex.Context(signedIn: true, sideColumn: false, blocksAds: true)

    private func titles(_ query: String, _ context: SettingsIndex.Context) -> [String] {
        SettingsIndex.results(for: query, in: context).map { String(localized: $0.title) }
    }

    @Test func findsASwitchByTitleOnItsPage() {
        let found = SettingsIndex.results(for: "haptics", in: signedOut)
        #expect(found.map(\.page) == [.general])
        #expect(titles("HAPTICS", signedOut) == ["Haptics"])
    }

    @Test func findsBySynonym() {
        #expect(titles("vibration", signedOut) == ["Haptics"])
    }

    @Test func titleMatchesComeBeforeSynonymMatches() {
        // "History" is a title on History, Sync and the privacy page's "Remember History", and a synonym elsewhere.
        let found = SettingsIndex.results(for: "history", in: signedIn)
        let firstSynonym = found.firstIndex { !String(localized: $0.title).localizedStandardContains("history") }
        let lastTitle = found.lastIndex { String(localized: $0.title).localizedStandardContains("history") }
        if let firstSynonym, let lastTitle { #expect(lastTitle < firstSynonym) }
    }

    @Test func everyWordMustMatch() {
        #expect(titles("lock fir", signedOut) == ["Lock Fir"])
    }

    @Test func aCurlyApostropheMatches() {
        #expect(SettingsIndex.matches("What's New", "what\u{2019}s"))
    }

    @Test func blankQueryFindsNothing() {
        #expect(SettingsIndex.results(for: "   ", in: signedOut).isEmpty)
    }

    @Test func hiddenControlsAreNotOffered() {
        #expect(!SettingsIndex.results(for: "workspace", in: signedOut).contains { $0.page == .workspaces })
        #expect(SettingsIndex.results(for: "workspace", in: signedIn).contains { $0.page == .workspaces })
        #expect(titles("full-width", signedOut).isEmpty)
        let noBlocking = SettingsIndex.Context(signedIn: false, sideColumn: false, blocksAds: false)
        #expect(titles("cookie pop-ups", noBlocking).isEmpty)
    }

    @Test func everyPageIsFoundByItsName() {
        let pages: [SettingsView.Page] = [.general, .search, .appearance, .sync, .workspaces, .tabs, .history, .passwords,
                                          .downloads, .privacy, .extensions]
        for page in pages {
            let title = String(localized: page.title)
            #expect(SettingsIndex.results(for: title, in: signedIn).contains { $0.page == page && String(localized: $0.title) == title })
        }
    }

    @Test func entriesAreUnique() {
        let ids = SettingsIndex.entries.map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
