import Testing
import WebKit
@testable import Fir

/// iOS keeps the app switcher's screenshot on disk, so the cover must be up whenever something private shows.
@MainActor @Suite struct PrivateCoverTests {
    @Test func coversThePrivateOverviewOverARegularTab() {
        let regular = BrowserTab()
        #expect(BrowserModel.showsPrivate(selected: regular, space: BrowserModel.privateSpace))
        #expect(!BrowserModel.showsPrivate(selected: regular, space: nil))
    }

    @Test func coversAPrivateTab() {
        let privateTab = BrowserTab(spaceID: BrowserModel.privateSpace, dataStore: .nonPersistent())
        #expect(BrowserModel.showsPrivate(selected: privateTab, space: nil))
    }
}

/// Every way off a private tab locks the ones left behind.
@MainActor @Suite(.serialized) final class PrivateLockTests {
    private let locks = UserDefaults.standard.object(forKey: SettingsKey.lockPrivateTabs)
    private let session = try? SessionStore.load()
    private let page = URL(string: "https://example.com/")!

    init() { UserDefaults.standard.set(true, forKey: SettingsKey.lockPrivateTabs) }

    deinit {
        UserDefaults.standard.set(locks, forKey: SettingsKey.lockPrivateTabs)
        if let session { SessionStore.save(session) }
    }

    /// A regular tab, and two private ones with the second in front.
    private func onPrivatePage() -> (BrowserModel, regular: BrowserTab, kept: BrowserTab, front: BrowserTab) {
        let model = BrowserModel()
        model.open(nil, in: nil)
        let regular = model.selected
        model.open(page, in: BrowserModel.privateSpace)
        let kept = model.selected
        model.open(page, in: BrowserModel.privateSpace)
        let front = model.selected
        #expect(front.isPrivate && kept !== front && !model.privateLocked)
        return (model, regular, kept, front)
    }

    @Test func choosingARegularTab() {
        let (model, regular, _, _) = onPrivatePage()
        model.select(regular)
        #expect(model.privateLocked)
    }

    /// Slides and the deck change the tab directly.
    @Test func slidingToARegularTab() {
        let (model, regular, _, _) = onPrivatePage()
        model.selectedID = regular.id
        #expect(model.privateLocked)
    }

    @Test func aNewRegularTab() {
        let (model, _, _, _) = onPrivatePage()
        model.open(nil, in: nil)
        #expect(model.privateLocked)
    }

    @Test func aLinkFromAnotherApp() {
        let (model, _, _, _) = onPrivatePage()
        model.openLinkAsTab(page)
        #expect(!model.selected.isPrivate)
        #expect(model.privateLocked)
    }

    @Test func betweenPrivateTabsNothingLocks() {
        let (model, _, kept, _) = onPrivatePage()
        model.select(kept)
        #expect(!model.privateLocked)
    }

    @Test func aClosedPrivateTabIsNotKeptForUndoOutOfSight() {
        let (model, _, kept, front) = onPrivatePage()
        model.close(front)
        #expect(model.undo?.tab === front)
        model.dropPrivateUndo()
        #expect(model.undo == nil)
        #expect(model.tabs.contains { $0 === kept })
    }
}

/// A launch before the first unlock can't read the saved tabs.
@MainActor @Suite(.serialized) struct RestoreTests {
    @Test func tabsComeBackOnceTheFileCanBeRead() throws {
        let file = URL.applicationSupportDirectory.appending(path: "session.json")
        let before = try? Data(contentsOf: file)
        defer {
            try? FileManager.default.removeItem(at: file)
            try? before?.write(to: file)
        }
        let saved = SessionStore.Tab(id: UUID(), url: URL(string: "https://example.com/"), title: "Example", spaceID: nil, lastViewed: .now)
        // A folder in its place fails the read as a locked phone does.
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        let model = BrowserModel()
        #expect(model.restorePending)
        model.save()

        try FileManager.default.removeItem(at: file)
        SessionStore.save(SessionStore.Session(tabs: [saved], selectedID: saved.id))
        model.restoreIfPending()
        #expect(!model.restorePending)
        #expect(model.tabs.map(\.id) == [saved.id])
        #expect(model.selectedID == saved.id)
    }
}
