import SwiftUI
import MozillaAppServices

/// Mozilla account state plus the remote tabs pulled from Firefox Sync.
@MainActor
@Observable
final class AccountService {
    static let clientID = MozillaAccount.clientID
    static let redirectURI = MozillaAccount.redirectURI
    static let contentServer = URL(string: "https://accounts.firefox.com")!

    private(set) var manager: FxAccountManager?
    private(set) var email: String?
    private(set) var remoteClients: [ClientRemoteTabs] = []

    /// Devices whose tabs the user turned off in Sync settings; kept on this iPhone only.
    private(set) var hiddenDevices = Set(UserDefaults.standard.stringArray(forKey: SettingsKey.hiddenDevices) ?? [])

    func setTabsShown(_ shown: Bool, for clientId: String) {
        if shown { hiddenDevices.remove(clientId) } else { hiddenDevices.insert(clientId) }
        UserDefaults.standard.set(Array(hiddenDevices), forKey: SettingsKey.hiddenDevices)
    }

    /// Devices whose tabs are shown, synced in the last two weeks; older ones are usually retired machines.
    var recentClients: [ClientRemoteTabs] {
        let cutoff = Int64((Date.now.timeIntervalSince1970 - 14 * 24 * 3600) * 1000)
        return remoteClients.filter { $0.lastModified >= cutoff && !hiddenDevices.contains($0.clientId) }
    }
    private(set) var zenWorkspaces: ZenWorkspaces?
    /// The "spaces" records as last fetched, before local changes are laid over them.
    private var spacesRecords: [[String: Any]] = []
    /// Pins and essentials added here, shown at once: Zen lists an essential in its layout only after it
    /// syncs, minutes later. Each stays until the fetched records show it.
    private var pendingAdds: [String: (record: [String: Any], container: String?)] = [:]
    private var pendingRemovals: Set<String> = []
    /// Those the server hasn't answered yet: one refused shows again, so its open tab keeps its mark until then.
    private var unansweredRemovals: Set<String> = []
    /// Every record Zen still has, as far as known here; nil before any Zen data.
    var zenRecordIDs: Set<String>? { zenWorkspaces?.recordIDs.union(unansweredRemovals) }
    /// Creates that failed: Zen never got these, so a failed removal has nothing to bring back.
    private(set) var neverAdded: Set<String> = []
    /// Renames and reorders made here, laid over the fetched records until a later read shows them.
    private var pendingEdits = ZenEdits()
    /// Records of a create that failed after it was sent: Zen may have them, and here the user got theirs back.
    /// Ids are never reused, so they stay hidden.
    private var abandoned: Set<String> = []
    /// Those of them still to be deleted in Zen, at the next sync. On disk: lost, one would turn up in Zen after all.
    private var owedDeletions = Set(UserDefaults.standard.stringArray(forKey: AccountService.owedDeletionsKey) ?? []) {
        didSet { UserDefaults.standard.set(owedDeletions.isEmpty ? nil : Array(owedDeletions), forKey: Self.owedDeletionsKey) }
    }
    private(set) var spacesError: String?
    private(set) var isSyncing = false
    private var syncQueued = false
    private(set) var lastSynced: Date?
    private(set) var lastError: String?
    // Stored, not derived from manager.hasAccount(): Observation can't see state inside the Rust account.
    private(set) var isSignedIn = false
    /// Mozilla ended this iPhone's sign-in: nothing syncs until the user signs in again. On disk, as Mozilla's
    /// code may later call the account fine with its sync key gone.
    private(set) var needsSignIn = UserDefaults.standard.bool(forKey: AccountService.needsSignInKey)
    /// A sign-out hasn't removed the account's data yet. On disk, so closing Fir doesn't drop the wipe.
    private(set) var wipeOwed = UserDefaults.standard.bool(forKey: AccountService.wipeOwedKey)
    /// Grows with each wipe, for what other parts of Fir hold of the account.
    private(set) var wipes = 0
    @ObservationIgnored private var signOutTask: Task<Void, Never>?
    @ObservationIgnored private var newInstall = false

    private static let needsSignInKey = "accountNeedsSignIn"
    private static let wipeOwedKey = "accountWipeOwed"
    private static let accountToConfirmKey = "accountToConfirm"
    private static let owedDeletionsKey = "zenOwedDeletions"
    private static let accountIDKey = "accountID"

    private func setNeedsSignIn(_ needed: Bool) {
        needsSignIn = needed
        UserDefaults.standard.set(needed, forKey: Self.needsSignInKey)
    }

    private func setWipeOwed(_ owed: Bool) {
        wipeOwed = owed
        UserDefaults.standard.set(owed, forKey: Self.wipeOwedKey)
    }

    /// The email whose data was kept for signing in again; nothing syncs until the new sign-in proves to be its own.
    private var accountToConfirm: String? {
        get { UserDefaults.standard.string(forKey: Self.accountToConfirmKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.accountToConfirmKey) }
    }

    /// Mozilla's id of the account whose data is here. It never changes, as the email can.
    private var accountID: String? {
        get { UserDefaults.standard.string(forKey: Self.accountIDKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.accountIDKey) }
    }
    /// The sign-in is gone but its data isn't: another account's sign-in will remove it.
    var keepsEarlierData: Bool { !isSignedIn && accountID != nil }

    /// For changes to Zen's records: none while the account signed in may be another than the one shown.
    private var writer: FxAccountManager? { accountToConfirm == nil ? manager : nil }

    private var tabsSync: RemoteTabsSync?
    /// Bumped by sign-out; a sync still running from before must not bring the old account's data back.
    private var generation = 0

    /// Other devices on the account that accept tabs sent from here, such as Zen on the Mac.
    private(set) var sendTargets: [Device] = []
    /// Tabs other devices sent here; the browser opens them and empties the list.
    var receivedTabs: [URL] = []
    /// How the account lists this iPhone, as the server last said; nil until the device list arrives.
    private(set) var deviceName: String?

    /// The last synced workspaces and devices, shown at launch while the first sync runs.
    init() {
        // Looked at before anything here writes a file.
        newInstall = Self.isNewInstall(support: .applicationSupportDirectory,
                                       onboarded: UserDefaults.standard.bool(forKey: SettingsKey.onboardingDone))
        abandoned = owedDeletions
        guard !wipeOwed, let cache = SyncCache.load() else { return }
        spacesRecords = cache.spaces
        remoteClients = cache.clients
        rebuildSpaces()
    }

    /// Only when Fir has nothing on disk. Any file means an earlier launch, and a folder that can't be read
    /// counts as one: an update must never sign anyone out.
    nonisolated static func isNewInstall(support: URL, onboarded: Bool) -> Bool {
        guard !onboarded else { return false }
        do {
            return try FileManager.default.contentsOfDirectory(atPath: support.path).isEmpty
        } catch CocoaError.fileReadNoSuchFile {
            return true
        } catch {
            return false
        }
    }

    func start() async {
        guard manager == nil else { return }
        let manager = FxAccountManager(
            config: FxAConfig(server: .release, clientId: Self.clientID, redirectUri: Self.redirectURI),
            deviceConfig: DeviceConfig(
                name: String(localized: "Fir on \(UIDevice.current.name)"),
                deviceType: .mobile,
                // Lets Zen list this iPhone under "Send Tab to Device".
                capabilities: [.sendTab]
            ),
            applicationScopes: [OAuthScope.profile, OAuthScope.oldSync, OAuthScope.session]
        )
        let result = await withCheckedContinuation { continuation in
            manager.initialize { continuation.resume(returning: $0) }
        }
        self.manager = manager
        NotificationCenter.default.addObserver(forName: .constellationStateUpdate, object: nil, queue: .main) { [weak self] note in
            guard let state = note.userInfo?["newState"] as? ConstellationState else { return }
            let targets = state.remoteDevices.filter { $0.capabilities.contains(.sendTab) }
            let name = state.localDevice?.displayName
            MainActor.assumeIsolated {
                // A list asked for before a sign-out can arrive after it.
                guard let self, self.isSignedIn else { return }
                self.sendTargets = targets
                if let name { self.deviceName = name }
            }
        }
        NotificationCenter.default.addObserver(forName: .accountAuthProblems, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isSignedIn else { return }
                self.setNeedsSignIn(true)
            }
        }
        tabsSync = try? RemoteTabsSync()
        // The keychain outlives a deleted app; a new install starts signed out. Not judged on a locked phone,
        // where files may be out of reach.
        if newInstall, UIApplication.shared.isProtectedDataAvailable { setWipeOwed(true) }
        // Before any other account work, also when Fir was closed during a sign-out.
        await finishSignOut(manager)
        // A switch to another account cut short: the new one stays signed in, and its first sync wipes.
        isSignedIn = manager.hasAccount() && (!wipeOwed || accountToConfirm != nil)
        if isSignedIn, manager.accountNeedsReauth() {
            setNeedsSignIn(true)
        } else if isSignedIn, needsSignIn, (try? await RemoteTabsSync.authInfo(for: manager)) != nil {
            // A check that failed on a bad network also reads as ended. With the sync key at hand, it wasn't.
            setNeedsSignIn(false)
        }
        if case .failure(let error) = result { lastError = "\(error)" }
        // Shown from the cache at launch; with no account (say, its keychain entry gone) it is someone's old data.
        if case .success = result, !isSignedIn {
            remoteClients = []
            spacesRecords = []
            zenWorkspaces = nil
            SyncCache.clear()
        }
        refreshProfile()
        if isSignedIn { await sync() }
    }

    /// The URL of the Mozilla sign-in page that starts the OAuth flow. Waits for an unfinished sign-out: the
    /// old account's data would sync into the new one.
    func beginSignIn() async -> URL? {
        guard let manager else { return nil }
        await finishSignOut(manager)
        // A sheet closed during the wait must not replace the flow of the next one.
        guard !wipeOwed || accountToConfirm != nil, !Task.isCancelled else { return nil }
        let result = await withCheckedContinuation { continuation in
            manager.beginAuthentication(
                entrypoint: "fir",
                scopes: [OAuthScope.profile, OAuthScope.oldSync]
            ) { continuation.resume(returning: $0) }
        }
        switch result {
        case .success(let url):
            // Also when only the data is left of an account. The first name noted wins: a later page may name the next one.
            if needsSignIn || accountID != nil { accountToConfirm = accountToConfirm ?? Self.email(in: url) ?? "" }
            return url
        case .failure(let error): lastError = "\(error)"; return nil
        }
    }

    /// Mozilla's page for signing in again names the account that was signed in.
    nonisolated static func email(in signInPage: URL) -> String? {
        URLComponents(url: signInPage, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "email" }?.value
    }

    /// False when it failed, with the reason in `lastError`.
    func finishSignIn(code: String, state: String) async -> Bool {
        guard let manager else { return false }
        let auth = FxaAuthData(code: code, state: state, actionQueryParam: "signin")
        let result = await withCheckedContinuation { continuation in
            manager.finishAuthentication(authData: auth) { continuation.resume(returning: $0) }
        }
        if case .failure(let error) = result { lastError = "\(error)"; return false }
        // Success only means the step ran: a failed code exchange reports it too.
        guard manager.hasAccount(), !wipeOwed || accountToConfirm != nil else {
            lastError = String(localized: "Couldn't finish signing in. Try again.")
            return false
        }
        setNeedsSignIn(false)
        isSignedIn = true
        refreshProfile()
        // Not awaited: the sheet closes after this, and a first sync can take a long while.
        Task { await sync() }
        return true
    }

    func signOut() async {
        guard let manager else { return }
        setWipeOwed(true)
        accountToConfirm = nil
        isSignedIn = false
        forgetAccount()
        await finishSignOut(manager)
    }

    /// Finishes the sign-out `wipeOwed` stands for. Callers share one run. A wipe owed by a switch of accounts is
    /// `confirmAccount`'s: signing out here would be the new account's.
    private func finishSignOut(_ manager: FxAccountManager) async {
        guard wipeOwed, accountToConfirm == nil else { return }
        if let signOutTask { return await signOutTask.value }
        let task = Task {
            _ = await withCheckedContinuation { continuation in
                manager.logout { continuation.resume(returning: $0) }
            }
            // A running sync still holds its token: a bookmarks engine merging after the wipe would upload every
            // deletion to the account.
            while isSyncing { try? await Task.sleep(for: .milliseconds(100)) }
            _ = await wipe()
            signOutTask = nil
        }
        signOutTask = task
        await task.value
    }

    /// False leaves the wipe owed: tried again before the next sign-in and at the next launch.
    private func wipe() async -> Bool {
        guard await tabsSync?.wipeLocalData() == true else {
            lastError = String(localized: "Couldn't remove the last account's data. Close Fir and open it again.")
            return false
        }
        Bookmarks.shared.clear()
        accountToConfirm = nil
        accountID = nil
        setNeedsSignIn(false)
        setWipeOwed(false)
        wipes += 1
        return true
    }

    /// What is in memory of the account, and its cache.
    private func forgetAccount() {
        generation += 1
        email = nil
        remoteClients = []
        spacesRecords = []
        pendingAdds = [:]
        pendingRemovals = []
        unansweredRemovals = []
        pendingEdits = ZenEdits()
        abandoned = []
        owedDeletions = []
        zenWorkspaces = nil
        sendTargets = []
        receivedTabs = []
        deviceName = nil
        lastError = nil
        spacesError = nil
        lastSynced = nil
        SyncCache.clear()
    }

    /// After signing in again over kept data: if it is another account, the data goes before anything syncs.
    private func confirmAccount(_ manager: FxAccountManager) async -> Bool {
        guard let expected = accountToConfirm else { return true }
        // Already known to be another one, with its wipe cut short.
        if !wipeOwed {
            let started = generation
            let found = await freshProfile(manager)
            guard started == generation else { return false }
            guard let found else {
                lastError = String(localized: "Couldn't finish signing in. Try again.")
                return false
            }
            if Self.isSameAccount(id: found.id, email: found.email, keptID: accountID, keptEmail: expected) {
                accountToConfirm = nil
                return true
            }
            setWipeOwed(true)
        }
        forgetAccount()
        let wiping = generation
        return await wipe() && wiping == generation
    }

    /// By Mozilla's id where it was kept: the email can change while the sign-in is ended, and a mismatch wipes.
    nonisolated static func isSameAccount(id: String, email: String, keptID: String?, keptEmail: String) -> Bool {
        if let keptID { return id == keptID }
        return email.lowercased() == keptEmail.lowercased()
    }

    /// The account's id and email as the server has them now; nil without an answer. The manager's own copy may
    /// still be from before the sign-in.
    private func freshProfile(_ manager: FxAccountManager) async -> (id: String, email: String)? {
        let (profiles, continuation) = AsyncStream.makeStream(of: (id: String, email: String).self)
        let observer = NotificationCenter.default.addObserver(forName: .accountProfileUpdate, object: nil, queue: .main) { note in
            if let profile = note.userInfo?["profile"] as? Profile { continuation.yield((profile.uid, profile.email)) }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        manager.refreshProfile(ignoreCache: true)
        let timeout = Task {
            try? await Task.sleep(for: .seconds(30))
            continuation.finish()
        }
        defer { timeout.cancel() }
        return await profiles.first { _ in true }
    }

    /// A request during a sync runs once more after it: edits rely on the sync that follows them.
    func sync() async {
        guard let manager, let tabsSync, isSignedIn, !needsSignIn else { return }
        guard !isSyncing else {
            syncQueued = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        guard await confirmAccount(manager) else { return }
        repeat {
            syncQueued = false
            await syncOnce(manager, tabsSync)
        } while syncQueued && isSignedIn && !needsSignIn
    }

    private func syncOnce(_ manager: FxAccountManager, _ tabsSync: RemoteTabsSync) async {
        let defaults = UserDefaults.standard
        var engines: [String] = []
        if defaults.bool(forKey: SettingsKey.syncTabs, default: true) { engines.append("tabs") }
        // The history engine exists only once Places has registered it.
        if defaults.bool(forKey: SettingsKey.syncHistory, default: true), HistoryStore.shared != nil { engines.append("history") }
        if defaults.bool(forKey: SettingsKey.syncBookmarks, default: true), HistoryStore.shared != nil { engines.append("bookmarks") }
        if defaults.bool(forKey: SettingsKey.syncPasswords, default: true), PasswordStore.shared != nil {
            engines.append(PasswordStore.engine)
        }
        // Zen's workspaces load alongside the tabs, not after them: the deck waits on both at launch.
        let loadsSpaces = defaults.bool(forKey: SettingsKey.syncWorkspaces, default: true)
        let generation = generation
        async let spaces: Void = loadsSpaces ? loadSpaces(manager) : ()
        do {
            var failure: String?
            if !engines.isEmpty {
                let synced = try await tabsSync.sync(with: manager, engines: engines)
                guard generation == self.generation else { return }
                remoteClients = synced.clients
                    .filter { !$0.remoteTabs.isEmpty }
                    .sorted { $0.lastModified > $1.lastModified }
                failure = synced.failure
            }
            lastError = failure
            if failure == nil { lastSynced = .now }
            if engines.contains("bookmarks") {
                await Bookmarks.shared.reload()
                guard generation == self.generation else { return }
            }
            // The profile fetch kicked off at sign-in has usually landed by now.
            showProfile()
        } catch {
            guard generation == self.generation else { return }
            lastError = "\(error)"
        }
        if !engines.contains("tabs") { remoteClients = [] }
        await spaces
        guard generation == self.generation else { return }
        if !loadsSpaces {
            spacesRecords = []
            zenWorkspaces = nil
        }
        SyncCache.save(spaces: spacesRecords, clients: remoteClients)
        await fetchDeviceCommands(manager)
    }

    /// Renames this iPhone on the account; Zen's Send Tab list and the synced tabs pick the name up from there.
    func rename(_ name: String) {
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.deviceNameLimit))
        guard !name.isEmpty, name != deviceName, let constellation = manager?.deviceConstellation() else { return }
        // deviceName waits for the server's device list: a rename that failed offline mustn't look saved.
        constellation.setLocalDeviceName(name: name)
    }

    static let deviceNameLimit = 60

    /// Sends a page to another device's browser.
    func send(_ url: URL, title: String, to device: Device) async -> Bool {
        guard let constellation = manager?.deviceConstellation() else { return false }
        return await withCheckedContinuation { continuation in
            constellation.sendEventToDevice(targetDeviceId: device.id,
                                            e: .sendTab(title: title, url: url.absoluteString)) {
                if case .success = $0 { continuation.resume(returning: true) } else { continuation.resume(returning: false) }
            }
        }
    }

    /// Without push, tabs sent here wait on the server until asked for; every sync asks.
    private func fetchDeviceCommands(_ manager: FxAccountManager) async {
        guard let constellation = manager.deviceConstellation() else { return }
        constellation.refreshState()
        let generation = generation
        let result = await withCheckedContinuation { continuation in
            constellation.pollForCommands { continuation.resume(returning: $0) }
        }
        guard generation == self.generation, case .success(let commands) = result else { return }
        for case .tabReceived(_, let payload) in commands {
            if let url = payload.entries.last.flatMap({ URL(string: $0.url) }) { receivedTabs.append(url) }
        }
    }

    /// Adds a page to Zen as its own "Pin Tab" or "Add to Essentials" would: one new tab record in the
    /// "spaces" collection, which Zen creates on its next sync. A pin belongs to `space`; an essential to
    /// the space's container, or the default one for a tab outside any space, so it shows in every space
    /// using it. Returns the record id.
    func addToZen(_ url: URL, title: String, in space: ZenWorkspaces.Space?, essential: Bool,
                  id: String = AccountService.newRecordID(), folderID: String? = nil) async -> String? {
        guard let manager = writer else { return nil }
        let generation = generation
        let record = Self.tabRecord(id: id, url: url, title: title, in: space, essential: essential, folderID: folderID)
        pendingAdds[id] = (record, essential ? space?.container ?? ZenWorkspaces.defaultContainer : nil)
        rebuildSpaces()
        do {
            try await SyncStorageReader(auth: RemoteTabsSync.authInfo(for: manager)).upload([record], to: "spaces")
            return id
        } catch {
            guard generation == self.generation else { return nil }
            takeBack([id], after: error)
            return nil
        }
    }

    /// Undoes a create that failed. If it was sent, Zen may have some of it, or all with only the reply lost.
    private func takeBack(_ ids: [String], after error: any Error) {
        for id in ids { pendingAdds[id] = nil }
        neverAdded.formUnion(ids)
        if case SyncStorageReader.ReaderError.unconfirmed = error {
            abandoned.formUnion(ids)
            owedDeletions.formUnion(ids)
            Task { await sync() }
        }
        rebuildSpaces()
        spacesError = "\(error)"
    }

    /// Zen's own id format: milliseconds, then a bare UUID.
    nonisolated static func newRecordID() -> String {
        "\(Int(Date.now.timeIntervalSince1970 * 1000))-\(UUID().uuidString.lowercased())"
    }

    /// Changes one record of Zen's: read fresh, changed, and written back only if nobody wrote it meanwhile,
    /// else read again. Shown at once, and undone if it never lands.
    private func updateZenRecord(_ id: String, _ change: @escaping ([String: Any]) -> [String: Any]) async -> Bool {
        guard let manager = writer else { return false }
        let generation = generation
        let edit = pendingEdits.add(change, to: id)
        rebuildSpaces()
        do {
            let storage = SyncStorageReader(auth: try await RemoteTabsSync.authInfo(for: manager))
            for _ in 0..<3 {
                var (record, modified) = try await storage.record(id, in: "spaces")
                record["data"] = change(record["data"] as? [String: Any] ?? [:])
                do {
                    try await storage.replace(record, in: "spaces", ifUnmodifiedSince: modified)
                    pendingEdits.land(edit)
                    return true
                } catch SyncStorageReader.ReaderError.conflict {
                    continue
                }
            }
            throw SyncStorageReader.ReaderError.conflict
        } catch {
            guard generation == self.generation else { return false }
            pendingEdits.drop([edit])
            rebuildSpaces()
            spacesError = "\(error)"
            return false
        }
    }

    /// A nil icon leaves the record's alone; an empty one clears it.
    func renameZenSpace(_ id: String, to name: String, icon: String?) async -> Bool {
        await updateZenRecord(id) { data in
            var data = data
            data["name"] = name
            if let icon { data["icon"] = icon.isEmpty ? NSNull() : icon }
            return data
        }
    }

    /// Zen's workspace order; the layout record also holds every container's essentials, which stay as read.
    func reorderZenSpaces(_ ids: [String]) async -> Bool {
        let done = await updateZenRecord("layout") { data in
            var data = data
            // Fir's list may be behind: a workspace made on the computer since stays, one deleted stays gone.
            let current = data["spaces"] as? [String] ?? ids
            data["spaces"] = ids.filter(current.contains) + current.filter { !ids.contains($0) }
            return data
        }
        if done { Task { await sync() } }
        return done
    }

    /// Asks Zen to delete a workspace. Zen confirms on the computer first, and closes its tabs there.
    func deleteZenSpace(_ id: String) async -> Bool {
        await removeFromZen(id)
    }

    /// A new Zen workspace, as Zen makes one: its default theme and container, nothing in it yet.
    func createZenSpace(named name: String, icon: String?) async -> Bool {
        guard let manager = writer else { return false }
        let generation = generation
        let uuid = "{\(UUID().uuidString.lowercased())}"
        let record: [String: Any] = [
            "id": uuid, "kind": "space",
            "data": [
                "uuid": uuid, "name": name, "icon": icon ?? NSNull(),
                "theme": ["type": "gradient", "gradientColors": [Any](), "opacity": 0.5, "texture": 0] as [String: Any],
                "containerGuid": NSNull(), "children": [String](),
            ] as [String: Any],
        ]
        pendingAdds[uuid] = (record, nil)
        rebuildSpaces()
        do {
            try await SyncStorageReader(auth: RemoteTabsSync.authInfo(for: manager)).upload([record], to: "spaces")
            return true
        } catch {
            guard generation == self.generation else { return false }
            takeBack([uuid], after: error)
            return false
        }
    }

    /// A new Zen folder holding pages, sent in one batch: Zen applies folders before tabs, so the tabs
    /// land inside it. False when the server didn't take them all.
    func createZenFolder(id: String, named name: String, in space: ZenWorkspaces.Space,
                         tabs: [(id: String, url: URL, title: String)]) async -> Bool {
        guard let manager = writer else { return false }
        let generation = generation
        let folder: [String: Any] = [
            "id": id, "kind": "folder",
            "data": [
                "folderId": id, "name": name, "icon": NSNull(), "workspaceUuid": space.id,
                "parentFolderId": NSNull(), "live": NSNull(), "children": tabs.map(\.id),
            ] as [String: Any],
        ]
        let records = tabs.map { Self.tabRecord(id: $0.id, url: $0.url, title: $0.title, in: space, essential: false, folderID: id) }
        pendingAdds[id] = (folder, nil)
        for (tab, record) in zip(tabs, records) { pendingAdds[tab.id] = (record, nil) }
        rebuildSpaces()
        do {
            try await SyncStorageReader(auth: RemoteTabsSync.authInfo(for: manager)).upload([folder] + records, to: "spaces")
            return true
        } catch {
            guard generation == self.generation else { return false }
            takeBack([id] + tabs.map(\.id), after: error)
            return false
        }
    }

    /// A pinned tab, an essential, or a folder's tab, as Zen's own sync writes one.
    private static func tabRecord(id: String, url: URL, title: String, in space: ZenWorkspaces.Space?,
                                  essential: Bool, folderID: String?) -> [String: Any] {
        let guid = space?.container ?? ZenWorkspaces.defaultContainer
        let container: Any = guid == ZenWorkspaces.defaultContainer ? NSNull() : guid
        return [
            "id": id, "kind": "tab",
            "data": [
                "tabId": id, "url": url.absoluteString, "title": title, "icon": NSNull(),
                "containerGuid": container, "essential": essential, "pinned": true,
                "workspaceUuid": essential ? NSNull() : space?.id as Any, "folderId": folderID ?? NSNull() as Any,
                "staticLabel": NSNull(), "hasStaticIcon": false, "defaultContainer": false,
            ] as [String: Any],
        ]
    }

    /// Removes a pin or essential this app added; Zen closes the tab when the tombstone reaches it.
    /// False when the deletion didn't reach the server; the item then shows again, as Zen still has it.
    @discardableResult func removeFromZen(_ id: String) async -> Bool {
        await removeFromZen([id])
    }

    /// Several of Zen's records gone in one batch, such as a folder and its tabs.
    @discardableResult func removeFromZen(_ ids: [String]) async -> Bool {
        guard let manager = writer else { return false }
        let generation = generation
        let hidden = ids.filter { pendingAdds.removeValue(forKey: $0) == nil }
        pendingRemovals.formUnion(hidden)
        unansweredRemovals.formUnion(hidden)
        defer { unansweredRemovals.subtract(hidden) }
        rebuildSpaces()
        do {
            try await SyncStorageReader(auth: RemoteTabsSync.authInfo(for: manager))
                .upload(ids.map(Self.deletion), to: "spaces")
            return true
        } catch {
            guard generation == self.generation else { return false }
            pendingRemovals.subtract(hidden)
            rebuildSpaces()
            spacesError = "\(error)"
            return false
        }
    }

    private static func deletion(of id: String) -> [String: Any] { ["id": id, "deleted": true] }

    /// The fetched records with this device's pending pins and essentials laid over them; a pending change
    /// is dropped once the fetched records already show it.
    private func rebuildSpaces() {
        let live = spacesRecords.filter { $0["deleted"] as? Bool != true }
        let ids = Set(live.compactMap { $0["id"] as? String })
        let layoutEssentials = ((live.first { $0["id"] as? String == "layout" }?["data"] as? [String: Any])?["essentials"]
            as? [String: [String]] ?? [:]).values.flatMap { $0 }
        for (id, pending) in pendingAdds {
            let shown = pending.container == nil ? ids.contains(id) : layoutEssentials.contains(id)
            if shown { pendingAdds[id] = nil }
        }
        pendingRemovals = pendingRemovals.filter { ids.contains($0) || layoutEssentials.contains($0) }

        var records = spacesRecords.filter {
            let id = $0["id"] as? String ?? ""
            return !pendingRemovals.contains(id) && !abandoned.contains(id)
        }
        records += pendingAdds.compactMap { ids.contains($0.key) ? nil : $0.value.record }
        let essentials = pendingAdds.compactMap { id, pending in pending.container.map { (id, $0) } }
        if !essentials.isEmpty || !pendingRemovals.isEmpty,
           let index = records.firstIndex(where: { $0["id"] as? String == "layout" }) {
            var layout = records[index]
            var data = layout["data"] as? [String: Any] ?? [:]
            var lists = data["essentials"] as? [String: [String]] ?? [:]
            for key in lists.keys { lists[key]?.removeAll { pendingRemovals.contains($0) } }
            for (id, container) in essentials where !(lists[container]?.contains(id) ?? false) {
                lists[container, default: []].append(id)
            }
            data["essentials"] = lists
            layout["data"] = data
            records[index] = layout
        }
        records = pendingEdits.applied(to: records)
        zenWorkspaces = records.isEmpty ? nil : ZenWorkspaces(records: records)
    }

    private func loadSpaces(_ manager: FxAccountManager) async {
        let generation = generation
        do {
            let reader = SyncStorageReader(auth: try await RemoteTabsSync.authInfo(for: manager))
            let owed = owedDeletions
            if !owed.isEmpty, (try? await reader.upload(owed.map(Self.deletion), to: "spaces")) != nil {
                owedDeletions.subtract(owed)
            }
            // Only edits that landed before this read are sure to be in it.
            let landed = pendingEdits.landed
            let records = try await reader.records(in: "spaces")
            guard generation == self.generation else { return }
            pendingEdits.drop(landed)
            spacesRecords = records
            rebuildSpaces()
            spacesError = nil
        } catch {
            guard generation == self.generation else { return }
            spacesError = "\(error)"
        }
    }

    private func refreshProfile() {
        showProfile()
        if email == nil, isSignedIn { manager?.refreshProfile() }
    }

    private func showProfile() {
        let profile = manager?.accountProfile()
        email = profile?.email
        // Not while signing in again: this would be the new account's id on the old one's data.
        if let profile, accountToConfirm == nil, !needsSignIn { accountID = profile.uid }
    }
}

/// Synced workspaces and other devices' tabs kept on disk, so a fresh launch shows them at once.
private enum SyncCache {
    private static var url: URL { URL.applicationSupportDirectory.appending(path: "sync-cache.json") }

    static func load() -> (spaces: [[String: Any]], clients: [ClientRemoteTabs])? {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let clients = (json["clients"] as? [[String: Any]] ?? []).compactMap { client -> ClientRemoteTabs? in
            guard let id = client["id"] as? String, let name = client["name"] as? String else { return nil }
            let tabs = (client["tabs"] as? [[String: Any]] ?? []).map { tab in
                RemoteTabRecord(title: tab["title"] as? String ?? "", urlHistory: tab["urls"] as? [String] ?? [],
                                icon: nil, lastUsed: (tab["lastUsed"] as? NSNumber)?.int64Value ?? 0,
                                pinned: tab["pinned"] as? Bool ?? false)
            }
            return ClientRemoteTabs(clientId: id, clientName: name,
                                    deviceType: client["mobile"] as? Bool == true ? .mobile : .desktop,
                                    lastModified: (client["modified"] as? NSNumber)?.int64Value ?? 0,
                                    remoteTabs: tabs, tabGroups: [:], windows: [:])
        }
        return (json["spaces"] as? [[String: Any]] ?? [], clients)
    }

    /// Writing took ~45 ms on the main thread. Clearing shares the queue, so a pending write can't outlive sign-out.
    private static let queue = DispatchQueue(label: "Fir.syncCache", qos: .utility)

    static func save(spaces: [[String: Any]], clients: [ClientRemoteTabs]) {
        queue.async { write(spaces: spaces, clients: clients) }
    }

    private static func write(spaces: [[String: Any]], clients: [ClientRemoteTabs]) {
        let json: [String: Any] = [
            "spaces": spaces,
            "clients": clients.map { client in
                [
                    "id": client.clientId, "name": client.clientName, "mobile": client.deviceType == .mobile,
                    "modified": client.lastModified,
                    "tabs": client.remoteTabs.map {
                        ["title": $0.title, "urls": $0.urlHistory, "lastUsed": $0.lastUsed, "pinned": $0.pinned] as [String: Any]
                    },
                ] as [String: Any]
            },
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: json) else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    static func clear() { queue.async { try? FileManager.default.removeItem(at: url) } }
}
