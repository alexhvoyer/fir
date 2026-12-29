import Foundation
import Testing
import WebKit
@testable import Fir

/// What of a tab's Back and Forward reaches the session file, and when it goes.
@MainActor @Suite(.serialized) struct TabHistoryTests {
    private let first = URL(string: "https://example.com/first")!
    private let second = URL(string: "https://example.com/second")!

    private func saved(_ history: Data?, space: String? = nil, viewed: Date = .now) -> SessionStore.Tab {
        SessionStore.Tab(id: UUID(), url: second, title: "Second", spaceID: space, lastViewed: viewed, history: history)
    }

    /// Visits both pages without the network.
    private func visitPages(in tab: BrowserTab) async throws {
        for url in [first, second] {
            tab.webView.loadSimulatedRequest(URLRequest(url: url), responseHTML: "<p>\(url.lastPathComponent)</p>")
            for _ in 0..<400 where tab.pageURL != url || tab.webView.isLoading { try await Task.sleep(for: .milliseconds(50)) }
        }
        try #require(tab.webView.backForwardList.backItem?.url == first)
    }

    @Test func aTabNotOpenedHandsItsHistoryOn() {
        let history = Data("history".utf8)
        let tab = BrowserTab(restoring: saved(history))
        #expect(tab.savedHistory == history)
        #expect(tab.existingWebView == nil)
    }

    @Test func aRestoredTabGoesBack() async throws {
        let tab = BrowserTab()
        try await visitPages(in: tab)
        let history = try #require(tab.savedHistory)
        let restored = BrowserTab(restoring: saved(history))
        restored.loadIfNeeded()
        #expect(restored.webView.backForwardList.backList.map(\.url) == [first])
        #expect(restored.webView.backForwardList.currentItem?.url == second)
    }

    @Test func unreadableOrForeignHistoryLoadsTheAddress() async throws {
        let broken = BrowserTab(restoring: saved(Data("junk".utf8)))
        broken.loadIfNeeded()
        #expect(broken.webView.url == second)

        let tab = BrowserTab()
        try await visitPages(in: tab)
        var other = saved(tab.savedHistory)
        other = SessionStore.Tab(id: other.id, url: URL(string: "https://example.com/third")!, title: "", spaceID: nil, history: other.history)
        let foreign = BrowserTab(restoring: other)
        foreign.loadIfNeeded()
        #expect(foreign.webView.url?.lastPathComponent == "third")
    }

    @Test func privateTabsAndRememberHistoryOffSaveNone() {
        let history = Data("history".utf8)
        #expect(BrowserTab(restoring: saved(history, space: BrowserModel.privateSpace)).savedHistory == nil)
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: SettingsKey.rememberHistory)
        defer { defaults.set(before, forKey: SettingsKey.rememberHistory) }
        defaults.set(false, forKey: SettingsKey.rememberHistory)
        #expect(BrowserTab(restoring: saved(history)).savedHistory == nil)
    }

    @Test func aClearedLiveTabStaysOffTheDisk() async throws {
        let tab = BrowserTab()
        try await visitPages(in: tab)
        #expect(tab.savedHistory != nil)
        tab.forgetHistory()
        #expect(tab.savedHistory == nil)
        try await visitPages(in: tab)
        #expect(tab.savedHistory == nil, "its list still holds the cleared pages")
    }

    @Test func clearingASpanKeepsTabsNotUsedInIt() throws {
        let history = Data("history".utf8)
        let old = saved(history, viewed: .now.addingTimeInterval(-7200))
        let recent = saved(history, viewed: .now.addingTimeInterval(-60))
        let front = saved(history, viewed: .now.addingTimeInterval(-7200))
        let before = try SessionStore.load()
        defer { if let before { SessionStore.save(before) } }
        SessionStore.save(SessionStore.Session(tabs: [old, recent, front], selectedID: front.id))
        let model = BrowserModel()
        func kept() -> [UUID] { model.tabs.filter { $0.savedHistory != nil }.map(\.id) }
        #expect(kept() == [old.id, recent.id, front.id])
        model.forgetTabHistory(since: .now.addingTimeInterval(-3600))
        #expect(kept() == [old.id])
        model.forgetTabHistory(since: nil)
        #expect(kept().isEmpty)
    }

    // MARK: - Over a local server

    private func open(_ url: URL, in tab: BrowserTab) async throws {
        tab.load(url)
        try await settle(tab, at: url)
    }

    private func settle(_ tab: BrowserTab, at url: URL) async throws {
        for _ in 0..<400 where tab.pageURL != url || tab.webView.isLoading { try await Task.sleep(for: .milliseconds(50)) }
        try #require(tab.pageURL == url)
    }

    private func page(_ name: String) -> URL { URL(string: PageServer.shared.url(name))! }

    /// Sends a form with a password from the page, or from a frame in it.
    private func sendForm(to name: String, in tab: BrowserTab, frame: Bool = false) async throws {
        let target = frame ? "document.body.append(Object.assign(document.createElement('iframe'), {name: 'f'})); f.target = 'f';" : ""
        _ = try await tab.webView.evaluateJavaScript("""
            var f = document.createElement('form'); f.method = 'post'; f.action = '/\(name)';
            f.innerHTML = '<input type="password" name="p" value="typedsecret">';
            document.body.append(f); \(target) f.submit(); 1
            """)
    }

    @Test func aSentFormStaysOffTheDisk() async throws {
        let tab = BrowserTab()
        try await open(page("login"), in: tab)
        #expect(tab.savedHistory != nil)
        try await sendForm(to: "result", in: tab)
        try await settle(tab, at: page("result"))
        let state = try #require(tab.webView.interactionState as? Data)
        #expect(state.range(of: Data("typedsecret".utf8)) != nil, "WebKit no longer keeps forms: the rule can go")
        #expect(tab.savedHistory == nil)
        try await open(page("after"), in: tab)
        #expect(tab.savedHistory == nil, "the form is still under Back")
    }

    @Test func aFormInAFrameStaysOffTheDisk() async throws {
        let tab = BrowserTab()
        try await open(page("outer"), in: tab)
        #expect(tab.savedHistory != nil)
        try await sendForm(to: "inner", in: tab, frame: true)
        for _ in 0..<400 where PageServer.shared.count("inner") == 0 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(tab.savedHistory == nil)
    }

    @Test func aFormAnsweredWithARedirectIsKept() async throws {
        let tab = BrowserTab()
        try await open(page("signin"), in: tab)
        try await sendForm(to: "moved-home", in: tab)
        try await settle(tab, at: page("home"))
        let history = try #require(tab.savedHistory)
        #expect(history.range(of: Data("typedsecret".utf8)) == nil)
    }

    @Test func aRestoredPageIsLoadedAfresh() async throws {
        let tab = BrowserTab()
        try await open(page("news-start"), in: tab)
        try await open(page("news"), in: tab)
        let before = PageServer.shared.count("news")
        let restored = BrowserTab(restoring: SessionStore.Tab(id: UUID(), url: page("news"), title: "", spaceID: nil, history: tab.savedHistory))
        restored.loadIfNeeded()
        for _ in 0..<400 where PageServer.shared.count("news") == before { try await Task.sleep(for: .milliseconds(50)) }
        #expect(PageServer.shared.count("news") > before)
        try await settle(restored, at: page("news"))
        #expect(restored.webView.backForwardList.backList.map(\.url) == [page("news-start")])
    }

    @Test func pagesOpenedWhileHistoryWasOffStayOffTheDisk() async throws {
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: SettingsKey.rememberHistory)
        defer { defaults.set(before, forKey: SettingsKey.rememberHistory) }
        let tab = BrowserTab()
        defaults.set(false, forKey: SettingsKey.rememberHistory)
        try await visitPages(in: tab)
        defaults.set(true, forKey: SettingsKey.rememberHistory)
        #expect(tab.savedHistory == nil)
    }

    @Test func aFormStillBeingSentStaysOffTheDisk() async throws {
        let tab = BrowserTab()
        try await open(page("slow-login"), in: tab)
        #expect(tab.savedHistory != nil)
        try await sendForm(to: "held-result", in: tab)
        for _ in 0..<400 where PageServer.shared.count("held-result") == 0 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(tab.savedHistory == nil)
    }

    @Test func tryAgainAfterAnOfflineRestoreKeepsTheList() async throws {
        let tab = BrowserTab()
        for name in ["down-one", "down-two", "down-three"] { try await open(page(name), in: tab) }
        tab.webView.goBack()
        try await settle(tab, at: page("down-two"))
        PageServer.shared.isDown = true
        defer { PageServer.shared.isDown = false }
        let restored = BrowserTab(restoring: SessionStore.Tab(id: UUID(), url: page("down-two"), title: "", spaceID: nil, history: tab.savedHistory))
        restored.loadIfNeeded()
        for _ in 0..<400 where restored.loadFailure == nil { try await Task.sleep(for: .milliseconds(50)) }
        try #require(restored.loadFailure != nil)
        PageServer.shared.isDown = false
        restored.retryFailedLoad()
        try await settle(restored, at: page("down-two"))
        #expect(restored.webView.backForwardList.backList.map(\.url) == [page("down-one")])
        #expect(restored.webView.backForwardList.forwardList.map(\.url) == [page("down-three")])
    }

    @Test func typedTextStaysOffTheDisk() async throws {
        let tab = BrowserTab()
        for redirected in [true, false] {
            try await open(page("checkout"), in: tab)
            let typed = try await tab.webView.evaluateJavaScript("""
                var f = document.createElement('form'); f.method = 'post'; f.action = '/moved-thanks';
                f.innerHTML = '<input type="text" name="card" id="card"><textarea name="note" id="note"></textarea>';
                document.body.append(f);
                for (const id of ['card', 'note']) {
                    document.getElementById(id).focus();
                    document.execCommand('insertText', false, 'typed' + id);
                }
                document.getElementById('card').value + document.getElementById('note').value
                """) as? String
            try #require(typed == "typedcardtypednote")
            if redirected {
                _ = try await tab.webView.evaluateJavaScript("f.submit(); 1")
                try await settle(tab, at: page("thanks"))
            } else {
                _ = try await tab.webView.evaluateJavaScript("location.href = '/left'; 1")
                try await settle(tab, at: page("left"))
            }
            // Several pages on, so the page is out of WebKit's memory too.
            for name in ["next-a", "next-b", "next-c", "next-d"] { try await open(page(name), in: tab) }
            let history = try #require(tab.savedHistory)
            #expect(history.range(of: Data(page("checkout").absoluteString.utf8)) != nil)
            for text in ["typedcard", "typednote"] {
                for encoding in [String.Encoding.utf8, .utf16LittleEndian, .utf16BigEndian] {
                    #expect(history.range(of: text.data(using: encoding)!) == nil)
                }
            }
        }
    }

    @Test func aPageDeletedFromHistoryIsFoundInTheList() async throws {
        let tab = BrowserTab()
        try await visitPages(in: tab)
        let other = URL(string: "https://example.com/other")!
        let unopened = BrowserTab(restoring: saved(tab.savedHistory))
        for holder in [tab, unopened] {
            #expect(holder.historyHolds(first))
            #expect(holder.historyHolds(second))
            #expect(!holder.historyHolds(other))
        }
    }
}
