import Foundation
import MozillaAppServices
import Observation

/// Counts deletions from history, so lists already drawn from it are read again.
@MainActor @Observable
final class HistoryDeletions {
    static let shared = HistoryDeletions()
    fileprivate(set) var count = 0
}

/// Browsing history and bookmarks in Mozilla's Places database; the Sync "history" and "bookmarks"
/// engines share them with Zen.
/// Calls block on SQLite, so callers stay off the main actor.
final class HistoryStore: @unchecked Sendable {
    /// The database can't be read while the phone is locked, so the open waits for it.
    static var shared: HistoryStore? { opener.value }
    private static let opener = StoreOpener<HistoryStore> {
        let dir = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        StoreFiles.deleteIfOwed("places.db")
        let store = try HistoryStore(path: dir.appendingPathComponent("places.db").path)
        store.api.registerWithSyncManager()
        return store
    }

    private let api: PlacesAPI

    init(path: String) throws {
        api = try PlacesAPI(path: path)
    }

    func wipeLocal() { deleteAll() }

    func recordVisit(_ url: URL, title: String?) {
        guard url.scheme == "https" || url.scheme == "http" else { return }
        try? api.getWriter().applyObservation(visitObservation: VisitObservation(
            url: url.absoluteString,
            title: title?.isEmpty == false ? title : nil,
            visitType: .link,
            at: Self.now
        ))
    }

    /// Most recent first, one row per page: Places keeps every visit, the list wants pages. Pages that share a
    /// `rowKey` share a row. Only a search goes back past the newest visits.
    func recent(limit: Int = 300, matching text: String = "") -> [Entry] {
        var seen = Set<String>()
        var rows: [Entry] = []
        forEachVisitBatch(of: limit * 3) { infos in
            for info in infos where Self.shownTypes.contains(info.visitType) && !info.isHidden && seen.insert(info.url).inserted {
                guard let entry = Entry(info), text.isEmpty || entry.matches(text) else { continue }
                if let key = entry.rowKey, !seen.insert(key).inserted { continue }
                rows.append(entry)
                if rows.count == limit { return false }
            }
            return !text.isEmpty
        }
        return rows
    }

    /// All visits, newest first, until `body` returns false or the task is cancelled.
    private func forEachVisitBatch(of size: Int, _ body: ([HistoryVisitInfo]) -> Bool) {
        guard let reader = try? api.openReader() else { return }
        var (bound, offset) = (Self.now, Int64(0))
        while !Task.isCancelled,
              let batch = try? reader.getVisitPageWithBound(bound: bound, offset: offset, count: Int64(size), excludedTypes: 0),
              !batch.infos.isEmpty, body(batch.infos) {
            (bound, offset) = (batch.bound, batch.offset)
        }
    }

    /// Matches by title and address, ranked by how often and recently a page was visited.
    func search(_ text: String, limit: Int = 6) -> [Entry] {
        let results = (try? api.openReader().queryAutocomplete(search: text, limit: Int32(limit))) ?? []
        return results.compactMap { result in
            URL(string: result.url).map { Entry(url: $0, title: result.title, date: nil, isRemote: false) }
        }
    }

    /// Most visited sites, weighted by how recently; for the start page when there are no Zen pins.
    func topSites(limit: Int = 8) -> [Entry] {
        let infos = (try? api.openReader().getTopFrecentSiteInfos(numItems: Int32(limit), thresholdOption: .skipOneTimePages)) ?? []
        return infos.compactMap { info in
            URL(string: info.url).map { Entry(url: $0, title: info.title ?? "", date: nil, isRemote: false) }
        }
    }

    /// A completed address: written the way people type it ("dtf.ru"), the page, and its title.
    struct Completion: Equatable {
        let text: String
        let url: URL
        /// The title of exactly that page, if it was visited; never another page's on the site.
        let title: String?
    }

    /// Places' own URL autofill, as in Firefox: the most frecent visited site starting with `text`, or nil.
    func autofill(_ text: String) -> Completion? {
        guard !text.isEmpty, !text.contains(" "),
              let match = try? api.openReader().matchUrl(query: text), let url = URL(string: match) else { return nil }
        var shown = match
        for prefix in ["https://", "http://", "www."] where shown.hasPrefix(prefix) {
            shown.removeFirst(prefix.count)
        }
        if shown.hasSuffix("/") { shown.removeLast() }
        guard shown.lowercased().hasPrefix(text.lowercased()) else { return nil }
        // From the visits: the autocomplete result stands the address in for a missing title.
        let visits = (try? api.openReader().getVisitPageWithBound(
            bound: Self.now, offset: 0, count: 1000, excludedTypes: 0
        ).infos) ?? []
        let title = visits.first { $0.url == match && !($0.title ?? "").isEmpty }?.title
        return Completion(text: shown, url: url, title: title)
    }

    /// Deletes every address that shares the entry's row, however old: one left would bring the row back.
    /// Found by a search, only those it matches: the row stood for no others. Returns the addresses.
    func delete(_ entry: Entry, matching text: String = "") -> [URL] {
        var urls: Set<URL> = [entry.url]
        if let key = entry.rowKey {
            forEachVisitBatch(of: 1000) { infos in
                for info in infos where info.title == entry.title {
                    if let other = Entry(info), other.rowKey == key, text.isEmpty || other.matches(text) { urls.insert(other.url) }
                }
                return true
            }
        }
        for url in urls { try? api.getWriter().deleteVisitsFor(url: url.absoluteString) }
        noteDeletion()
        return Array(urls)
    }

    /// Visits from `start` until now, for clearing the last few minutes or today.
    func deleteVisits(since start: Date) {
        try? api.getWriter().deleteVisitsBetween(start: PlacesTimestamp(start.timeIntervalSince1970 * 1000), end: Self.now)
        noteDeletion()
    }

    func deleteAll() {
        try? api.getWriter().deleteEverythingHistory()
        noteDeletion()
    }

    private func noteDeletion() {
        Task { @MainActor in HistoryDeletions.shared.count += 1 }
    }

    // MARK: - Bookmarks

    /// Firefox's top folders, Mobile first: Fir adds there, as Firefox for iOS does.
    static let bookmarkRoots = [BookmarkRoots.MobileFolderGUID, BookmarkRoots.ToolbarFolderGUID,
                                BookmarkRoots.MenuFolderGUID, BookmarkRoots.UnfiledFolderGUID]

    /// Each top folder with everything under it; nil while the database can't be read.
    func bookmarkTree() -> [BookmarkFolderData]? {
        guard let reader = try? api.openReader() else { return nil }
        return Self.bookmarkRoots.compactMap { try? reader.getBookmarksTree(rootGUID: $0, recursive: true) as? BookmarkFolderData }
    }

    func addBookmark(_ url: URL, title: String?) {
        _ = try? api.getWriter().createBookmark(
            parentGUID: BookmarkRoots.MobileFolderGUID, url: url.absoluteString, title: title?.isEmpty == false ? title : nil
        )
    }

    func deleteBookmark(_ guid: String) {
        _ = try? api.getWriter().deleteBookmarkNode(guid: guid)
    }

    /// Whether a wipe left nothing from before `started`; false too when the database can't be read.
    func isWiped(before started: Date) -> Bool {
        guard let folders = bookmarkTree(), folders.count == Self.bookmarkRoots.count,
              folders.allSatisfy({ ($0.children ?? []).isEmpty }),
              let visits = try? api.openReader().getVisitPageWithBound(bound: Self.now, offset: 0, count: 100, excludedTypes: 0)
        else { return false }
        return visits.infos.allSatisfy { Double($0.timestamp) >= (started.timeIntervalSince1970 * 1000).rounded(.down) }
    }

    /// For sign-out: everything under the top folders, which themselves can't be deleted.
    func wipeBookmarks() {
        guard let reader = try? api.openReader() else { return }
        let writer = api.getWriter()
        for root in Self.bookmarkRoots {
            let children = (try? reader.getBookmarksTree(rootGUID: root, recursive: false) as? BookmarkFolderData)?.childGUIDs ?? []
            for guid in children { _ = try? writer.deleteBookmarkNode(guid: guid) }
        }
    }

    struct Entry: Identifiable, Hashable {
        var id: URL { url }
        let url: URL
        let title: String
        let date: Date?
        /// Visited on another synced device, such as Zen on the Mac.
        let isRemote: Bool

        /// Search result pages differ only in tracking parameters; one row per title and site is enough.
        var rowKey: String? { title.isEmpty ? nil : "\(url.host() ?? "")|\(title)" }

        func matches(_ text: String) -> Bool {
            title.localizedCaseInsensitiveContains(text) || url.absoluteString.localizedCaseInsensitiveContains(text)
        }

        init(url: URL, title: String, date: Date?, isRemote: Bool) {
            self.url = url
            self.title = title
            self.date = date
            self.isRemote = isRemote
        }

        init?(_ info: HistoryVisitInfo) {
            guard let url = URL(string: info.url) else { return nil }
            self.init(url: url, title: info.title ?? "", date: Date(timeIntervalSince1970: Double(info.timestamp) / 1000),
                      isRemote: info.isRemote)
        }
    }

    private static let shownTypes: Set<VisitType> = [.link, .typed, .bookmark, .reload]

    private static var now: PlacesTimestamp { PlacesTimestamp(Date.now.timeIntervalSince1970 * 1000) }
}
