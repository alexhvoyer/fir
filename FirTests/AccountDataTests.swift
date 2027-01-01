import Foundation
import Testing
@testable import Fir

/// When an account's data may stay on this iPhone, and what is laid over Zen's records.
@Suite struct AccountDataTests {
    /// The keychain outlives a deleted app, so the first launch with nothing on disk must not find a sign-in.
    @Test func nothingOnDiskIsANewInstall() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        #expect(AccountService.isNewInstall(support: folder, onboarded: false))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(AccountService.isNewInstall(support: folder, onboarded: false))
    }

    /// An update must never sign anyone out.
    @Test func anEarlierLaunchIsNotANewInstall() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        #expect(!AccountService.isNewInstall(support: folder, onboarded: true))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "session.json")
        try Data().write(to: file)
        #expect(!AccountService.isNewInstall(support: folder, onboarded: false))
        // Not a folder that can be listed: unclear, so not new.
        #expect(!AccountService.isNewInstall(support: file, onboarded: false))
    }

    @Test func readsTheAccountFromTheSignInPage() throws {
        let page = try #require(URL(string: "https://accounts.firefox.com/oauth/force_auth?action=email&email=me%2Bfir%40example.com&state=1"))
        #expect(AccountService.email(in: page) == "me+fir@example.com")
        let plain = try #require(URL(string: "https://accounts.firefox.com/authorization?state=1"))
        #expect(AccountService.email(in: plain) == nil)
    }

    /// A changed email must not wipe the account's own data, nor a reused one keep another's.
    @Test func theAccountIsKnownByItsID() {
        #expect(AccountService.isSameAccount(id: "1", email: "new@example.com", keptID: "1", keptEmail: "old@example.com"))
        #expect(!AccountService.isSameAccount(id: "2", email: "me@example.com", keptID: "1", keptEmail: "me@example.com"))
        #expect(AccountService.isSameAccount(id: "1", email: "Me@example.com", keptID: nil, keptEmail: "me@example.com"))
        #expect(!AccountService.isSameAccount(id: "1", email: "you@example.com", keptID: nil, keptEmail: "me@example.com"))
    }

    @Test func uploadsAtMostAHundredRecordsAtOnce() {
        #expect(SyncStorageReader.batches(Array(0..<250)).map(\.count) == [100, 100, 50])
        #expect(SyncStorageReader.batches(Array(0..<250)).flatMap { $0 } == Array(0..<250))
        #expect(SyncStorageReader.batches(Array(0..<100)).count == 1)
        #expect(SyncStorageReader.batches([Int]()).isEmpty)
    }

    /// A read that began before the write landed must not bring the old name back.
    @Test func anEditCoversOlderRecordsUntilDropped() {
        var edits = ZenEdits()
        let id = edits.add(Self.rename("New"), to: "a")
        #expect(Self.name(in: edits.applied(to: Self.records)) == "New")
        edits.land(id)
        #expect(edits.landed == [id])
        #expect(Self.name(in: edits.applied(to: Self.records)) == "New")
        edits.drop(edits.landed)
        #expect(Self.name(in: edits.applied(to: Self.records)) == "Old")
    }

    @Test func aFailedEditTakesNoOtherWithIt() {
        var edits = ZenEdits()
        let failed = edits.add(Self.rename("First"), to: "a")
        _ = edits.add(Self.rename("Second"), to: "a")
        edits.drop([failed])
        #expect(Self.name(in: edits.applied(to: Self.records)) == "Second")
    }

    /// Repeated ids closed Fir at every launch, as the records are cached.
    @Test func readsAWorkspaceListedTwice() {
        let zen = ZenWorkspaces(records: [
            ["id": "layout", "kind": "layout", "data": ["spaces": ["s", "s"], "essentials": ["default": ["e", "e"]]] as [String: Any]],
            ["id": "s", "kind": "space", "data": ["name": "Work", "children": ["f", "f"]] as [String: Any]],
            ["id": "f", "kind": "folder", "data": ["name": "Docs", "workspaceUuid": "s", "children": ["t", "t"]] as [String: Any]],
            ["id": "t", "kind": "tab", "data": ["title": "Tab", "url": "https://a.test", "folderId": "f"]],
            ["id": "e", "kind": "tab", "data": ["title": "Essential", "url": "https://b.test", "essential": true] as [String: Any]],
        ])
        #expect(zen.spaces.map(\.id) == ["s"])
        #expect(zen.foldersBySpace["s"]?.map(\.id) == ["f"])
        #expect(zen.foldersBySpace["s"]?.first?.tabs.map(\.id) == ["t"])
        #expect(zen.essentials(in: nil).map(\.id) == ["e"])
    }

    private static let records: [[String: Any]] = [["id": "a", "data": ["name": "Old"]]]

    private static func rename(_ name: String) -> ZenEdits.Change {
        { data in
            var data = data
            data["name"] = name
            return data
        }
    }

    private static func name(in records: [[String: Any]]) -> String? {
        (records.first?["data"] as? [String: Any])?["name"] as? String
    }
}
