import Foundation
import Testing
@testable import Fir

/// What the History list finds and what a deletion takes with it, on a database of its own.
@Suite struct HistoryStoreTests {
    private let store: HistoryStore

    init() throws {
        store = try HistoryStore(path: FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).db").path)
    }

    private func visit(_ address: String, _ title: String) {
        store.recordVisit(URL(string: address)!, title: title)
    }

    @Test func aSearchGoesBackPastTheNewestPages() {
        visit("https://example.com/oldest", "Needle")
        for index in 0..<20 { visit("https://example.com/\(index)", "Page \(index)") }
        // The newest visits alone, six at this limit, don't hold it.
        #expect(!store.recent(limit: 2).contains { $0.title == "Needle" })
        #expect(store.recent(limit: 2, matching: "needle").map(\.title) == ["Needle"])
        #expect(store.recent(limit: 2, matching: "/oldest").map(\.title) == ["Needle"])
        #expect(store.recent(limit: 2, matching: "absent").isEmpty)
        #expect(Set(store.recent(limit: 100, matching: "page").map(\.title)).count == 20)
    }

    /// A sign-out clears its mark only by this, so what is left must count.
    @Test func aWipeCountsOnlyWhenNothingOlderIsLeft() {
        visit("https://example.com/", "Page")
        store.addBookmark(URL(string: "https://example.com/")!, title: "Page")
        #expect(!store.isWiped(before: .now.addingTimeInterval(1)))
        store.wipeLocal()
        #expect(!store.isWiped(before: .now.addingTimeInterval(1)))
        store.wipeBookmarks()
        #expect(store.isWiped(before: .now.addingTimeInterval(1)))
        let started = Date.now
        visit("https://example.com/later", "Visited since")
        #expect(store.isWiped(before: started))
    }

    @Test func deletingARowTakesEveryAddressInIt() {
        visit("https://example.com/?a=1", "Same")
        visit("https://example.com/?a=2", "Same")
        visit("https://example.org/?a=1", "Same")
        visit("https://example.com/other", "Other")
        let rows = store.recent(matching: "example.com").filter { $0.title == "Same" }
        #expect(rows.count == 1)
        let deleted = store.delete(rows[0])
        #expect(Set(deleted.map(\.absoluteString)) == ["https://example.com/?a=1", "https://example.com/?a=2"])
        #expect(Set(store.recent().map(\.url.absoluteString)) == ["https://example.org/?a=1", "https://example.com/other"])
    }

    @Test func deletingAFoundRowSparesWhatTheSearchDidNotFind() {
        visit("https://example.com/?a=1", "Same")
        visit("https://example.com/?a=2", "Same")
        let rows = store.recent(matching: "a=1")
        #expect(rows.count == 1)
        #expect(store.delete(rows[0], matching: "a=1").map(\.absoluteString) == ["https://example.com/?a=1"])
        #expect(store.recent().map(\.url.absoluteString) == ["https://example.com/?a=2"])
    }

    @Test func pagesWithNoTitleKeepTheirOwnRows() {
        visit("https://example.com/1", "")
        visit("https://example.com/2", "")
        let rows = store.recent()
        #expect(rows.count == 2)
        #expect(store.delete(rows[0]) == [rows[0].url])
        #expect(store.recent().map(\.url) == [rows[1].url])
    }

    @MainActor @Test func deletionsAreCounted() async throws {
        let before = HistoryDeletions.shared.count
        store.deleteAll()
        for _ in 0..<100 where HistoryDeletions.shared.count == before { try await Task.sleep(for: .milliseconds(20)) }
        #expect(HistoryDeletions.shared.count > before)
    }
}
