import AVFoundation
import CoreSpotlight
import SwiftUI
import MozillaAppServices

@main
struct FirApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var account = AccountService()
    @State private var browser = BrowserModel()
    @State private var lock = AppLock()
    @AppStorage(SettingsKey.appearance) private var appearance = Appearance.system
    @AppStorage(SettingsKey.accent) private var accent = Accent.pine
    @AppStorage(SettingsKey.onboardingDone) private var onboardingDone = false
    @Environment(\.scenePhase) private var scenePhase

    private var lockCovers: Bool { lock.isLocked || (AppLock.isEnabled && scenePhase != .active) }
    /// iOS keeps the app switcher's screenshot on disk. The overview can show private cards, and a private
    /// search sheet its query, with a regular tab selected.
    private var privateCovers: Bool {
        BrowserModel.showsPrivate(selected: browser.selected, space: browser.space) && scenePhase != .active
    }
    private var coverTitle: LocalizedStringKey { lockCovers ? "Fir is Locked" : "Private Browsing" }

    /// Never a private tab's page, or anything while Fir is locked.
    private var handoffURL: URL? {
        guard !lockCovers, !browser.selected.isPrivate, let url = browser.selected.pageURL,
              ["http", "https"].contains(url.scheme?.lowercased()) else { return nil }
        return url
    }

    init() {
        // Rust components (NSS, HTTP) must be initialized before any FxA or sync call.
        MozillaAppServices.initialize()
        DataProtection.upgradeExistingFiles()
        // Page audio plays on in the background and past the ring switch, as in Safari, and video can go
        // picture in picture. Off the main thread, where it held up the launch.
        Task.detached { try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback) }
        Viaduct.shared.initialize(userAgent: "Fir-iOS-FxA/0.1")
        // Installs from before onboarding existed already have tabs; only a fresh one gets it.
        // A lone blank tab may just be someone who left onboarding halfway.
        if (try? SessionStore.load())?.tabs.contains(where: { $0.url != nil }) == true {
            UserDefaults.standard.set(true, forKey: SettingsKey.onboardingDone)
        }
    }

    var body: some Scene {
        WindowGroup {
            BrowserView()
                .environment(account)
                .environment(browser)
                .overlay {
                    // Also hides the page in the app switcher, where the lock hasn't engaged yet. The
                    // window covers sheets; this covers the browser before the window exists.
                    if lockCovers || privateCovers { LockScreen(lock: lock, title: coverTitle) }
                }
                .onChange(of: [lockCovers || privateCovers, scenePhase == .active], initial: true) {
                    // A private search is dropped in the background: uncovered there, it could still get into the picture.
                    guard lockCovers || privateCovers || scenePhase == .active else { return }
                    LockWindow.show(lockCovers || privateCovers, lock: lock, tint: accent.color, title: coverTitle)
                }
                .fullScreenCover(isPresented: Binding(get: { !onboardingDone }, set: { onboardingDone = !$0 })) {
                    OnboardingView {
                        WhatsNew.markSeen()
                        onboardingDone = true
                    }
                        .environment(account)
                        .tint(accent.color)
                        .toggleStyle(AccentSwitch())
                }
                // On the windows rather than preferredColorScheme: that left an open sheet in the old
                // theme, and going back to System kept the last explicit one.
                .onChange(of: appearance, initial: true) { Appearance.apply(appearance) }
                .onChange(of: accent, initial: true) { Accent.apply(accent) }
                // The chosen accent for links, progress and selection; covers sheets too.
                .tint(accent.color)
                .task { await account.start() }
                .onAppear {
                    QuickAction.requests.handler = { browser.searchRequested = $0 == .newPrivateTab ? .privateTab : .newTab }
                    // A tab, not the link sheet: a search is the user's own, and a swipe down lost it.
                    SystemSearch.requests.handler = { browser.openLinkAsTab($0) }
                    NewTabRequest.requests.handler = {
                        switch $0 {
                        case .search: browser.searchRequested = .tab
                        case .tab: browser.searchRequested = .newTab
                        case .privateTab: browser.searchRequested = .privateTab
                        case .voice: browser.searchRequested = .voice
                        }
                    }
                }
                // "Search in app" from Spotlight, with what was typed there.
                .onContinueUserActivity(CSQueryContinuationActionType) { activity in
                    if let query = activity.userInfo?[CSSearchQueryString] as? String { SystemSearch.perform(query) }
                }
                #if DEBUG
                .task {
                    // The frame meter's 120 Hz display link would itself show in the CPU reading.
                    if ProcessInfo.processInfo.environment["FIR_CPU"] != nil { CPUMeter.start() } else { FrameMeter.shared.start() }
                }
                #endif
                .task { await ContentBlocker.shared.start() }
                .task { await Bookmarks.shared.reload() }
                .task { await ExtensionManager.shared.start(browser: browser) }
                // Each Zen folder's tabs become tabs of its workspace, kept in step with Zen.
                .onChange(of: account.zenWorkspaces?.foldersBySpace, initial: true) {
                    browser.mirror(account.zenWorkspaces)
                }
                // Kept through a launch without Zen data, so a tile's tab doesn't lose its site rule meanwhile.
                .onChange(of: account.zenWorkspaces?.tileIDs, initial: true) {
                    if let ids = account.zenWorkspaces?.tileIDs { browser.zenTileIDs = ids }
                }
                .onChange(of: account.zenRecordIDs, initial: true) {
                    if let ids = account.zenRecordIDs { browser.zenRecordIDs = ids }
                }
                .onChange(of: account.zenWorkspaces?.spaces.map(\.id), initial: true) {
                    browser.zenSpaceIDs = Set(account.zenWorkspaces?.spaces.map(\.id) ?? [])
                }
                // Sign-out promises that history leaves this iPhone.
                .onChange(of: account.isSignedIn) { if !account.isSignedIn { browser.forgetTabHistory(since: nil) } }
                // A wipe finished at launch, or by signing in to another account, changes no sign-in state.
                .onChange(of: account.wipes) { browser.forgetTabHistory(since: nil) }
                // Tabs sent from Zen open here, the last one in front.
                .onChange(of: account.receivedTabs, initial: true) {
                    guard !account.receivedTabs.isEmpty else { return }
                    let urls = account.receivedTabs
                    account.receivedTabs = []
                    for url in urls.dropLast() { browser.openInBackground(url, in: browser.defaultSpace ?? (browser.selected.isPrivate ? nil : browser.selected.spaceID)) }
                    if let last = urls.last { browser.openLinkAsTab(last) }
                }
                // The page in front continues on the Mac, as in Safari.
                .userActivity(NSUserActivityTypeBrowsingWeb, element: handoffURL) { url, activity in
                    activity.webpageURL = url
                }
                // The search widget opens firbrowser://search; web links come from other apps.
                // Data protection can lift after the app is already active: a locked launch restores then.
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
                    // A launch before the first unlock may have read the settings as empty, Lock Fir as off.
                    if browser.restorePending { lock.lock() }
                    browser.restoreIfPending()
                    Task { await Bookmarks.shared.reload() }
                }
                .onOpenURL { url in
                    switch url.scheme?.lowercased() {
                    case "firbrowser" where url.host() == "search": browser.searchRequested = .tab
                    // From the share extension's Open in Fir; web pages only, never file or script addresses.
                    case "firbrowser" where url.host() == "open":
                        if let link = OpenInFir.target(of: url) { browser.openLinkAsTab(link) }
                    case "http", "https":
                        DefaultBrowser.linkArrived()
                        browser.openLink(url)
                    default: break
                    }
                }
        }
        // Leaving the foreground is the last reliable moment before the app may be killed.
        .onChange(of: scenePhase) {
            switch scenePhase {
            case .background:
                lock.lock()
                browser.pausePrivateMedia()
                browser.stopMediaCapture(of: browser.livePages)
                // The app lock already asks on return; a second Face ID prompt for private tabs would race it.
                if !AppLock.isEnabled {
                    browser.lockPrivate()
                    browser.dropPrivateUndo()
                }
            case .active:
                if browser.restorePending { lock.lock() }
                Task { await lock.unlock() }
                browser.restoreIfPending()
                browser.sweepIdleTabs()
            default: break
            }
            if scenePhase != .active { browser.save() }
        }
        .commands { KeyCommands(browser: browser, locked: lockCovers) }
    }
}
