import SwiftUI
import WebKit

/// One tab, backed by its own WKWebView that lives as long as the tab, as in Safari. Page state is
/// mirrored from the web view through KVO so SwiftUI can observe it.
@MainActor
@Observable
final class BrowserTab: NSObject, Identifiable {
    let id: UUID
    /// Made on first use for restored and Zen folder tabs: one per tab at launch held the first frame up
    /// for about 120 ms with twenty tabs.
    @ObservationIgnored private var loadedWebView: PageWebView? {
        didSet { if holdsPage != (loadedWebView != nil) { holdsPage = loadedWebView != nil } }
    }
    /// Observed in place of the web view, which many views read: only cards marking an unloaded tab follow it.
    private(set) var holdsPage = false
    /// Opening it loads the page again: unloaded, restored and not opened since, or a folder tab never opened.
    var reloadsWhenOpened: Bool { url != nil && !holdsPage }

    var webView: PageWebView {
        if let loadedWebView { return loadedWebView }
        let made = Self.makeWebView(dataStore: .default())
        loadedWebView = made
        observe()
        return made
    }

    /// The web view if the tab has one yet; for code that visits every tab and must not make them all.
    var existingWebView: PageWebView? { loadedWebView }
    private(set) var snapshot: UIImage?
    /// The page in it. The snapshot stays through the start of the next one.
    private(set) var snapshotURL: URL?
    /// The Zen workspace this tab is in; nil for this iPhone's own tabs.
    private(set) var spaceID: String?
    private var pressWatch: PressWatch?
    private var holdTask: Task<Void, Never>?
    /// For a glance, the picture inside the link pressed to open it, which Save Image saves.
    var linkImage: LinkImage?
    /// The folder of this iPhone's own tabs it is in.
    var localFolderID: LocalFolder.ID?
    /// The pin of this iPhone's tabs it stands for; the pin outlives the tab.
    var localPinID: LocalPin.ID?
    /// The Zen essential or pinned tab it was opened from, whose tile brings it back instead of opening another.
    var tileID: String?

    private(set) var pageURL: URL?
    struct LoadFailure {
        let url: URL?
        let message: String
    }
    /// The last load failed and nothing replaced it. WebKit shows no error page of its own.
    private(set) var loadFailure: LoadFailure?
    private(set) var pageTitle = ""
    private(set) var isLoading = false
    /// The web view shows this page's content; false for a tab restored at launch until it loads, or
    /// after its content process died. Until then its saved snapshot stands in.
    private(set) var hasPainted = false
    private(set) var estimatedProgress = 0.0
    /// What shows around the page while WebKit's swipe moves it, so a hard flick shows no other colour.
    private(set) var pageBackground: UIColor?
    /// The system's find bar is up, in the place of Fir's own.
    private(set) var isFinding = false
    /// The page's theme-color, which Safari tints its iPad toolbar with.
    private(set) var pageThemeColor: UIColor?
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    /// The page looks like an article, so the bar offers Reader, as Safari does.
    private(set) var isReaderable = false
    /// Set when a page of a site marked "Always Use Reader" finishes; the browser shows its reader.
    var readerRequest: URL?
    /// Vertical scroll offset, for collapsing the bar.
    private(set) var scrollY: CGFloat = 0
    /// The page sits at its end, or bounces past it: offset changes there come from the bar's inset and the bounce.
    private(set) var scrolledToEnd = false
    /// A finger is on the page; the bar settles only once it lifts and the scroll stops.
    private(set) var isTouching = false
    /// What letting go of a page pulled down from its top does.
    enum PullAction: Int { case newTab = -1, reload = 0, close = 1 }
    struct Pull: Equatable {
        var distance: CGFloat
        var pick: PullAction
        var armed: Bool { distance >= BrowserTab.pullThreshold }
    }
    static let pullThreshold: CGFloat = 60
    static var pullActionsEnabled: Bool { UserDefaults.standard.bool(forKey: SettingsKey.pullDownActions, default: true) }
    /// The page is pulled down from its top, for the pull-down actions.
    private(set) var pull: Pull?
    /// A pull let go past the threshold, with how far the page was down; the page view performs it and clears it.
    struct PullRelease: Equatable {
        var action: PullAction
        var distance: CGFloat
    }
    var pullRelease: PullRelease?
    /// Where the finger was when a pan began with the page at its top; nil for any other pan.
    @ObservationIgnored private var pullStart: CGPoint?
    /// Where a blank tab's start page last came to rest, for its card and transitions.
    var startPageOffset: CGFloat = 0
    /// Where it is now, mid-glide too; not observed, as it changes every frame of a scroll.
    @ObservationIgnored var liveStartPageOffset: CGFloat = 0

    /// A restored tab keeps its address here until first shown, so launch doesn't load every page.
    private var pendingURL: URL?
    /// pageURL stays nil until the first navigation commits; a save in that window must not lose the address.
    private var requestedURL: URL?
    private let restoredTitle: String?
    private var lastCrash: Date?
    /// The plain address HTTPS-Only last sent to https, so a failure there can offer it back.
    @ObservationIgnored private var upgradedFrom: URL?
    /// The https load that took its place, and whether plain http was asked for again meanwhile: by the site's
    /// redirect, which ends this load, or by a script on the old page, which says nothing about the site.
    @ObservationIgnored private var upgradeNavigation: WKNavigation?
    @ObservationIgnored private var askedPlainAgain = false
    /// Upgrades with no page in between: sites that send each other back to http would go round for good.
    @ObservationIgnored private var upgradesInARow = 0
    @ObservationIgnored private var upgradeTimeout: Task<Void, Never>?
    /// Dialogs since the page committed; see `mayShowDialog`.
    @ObservationIgnored private var dialogsThisPage = 0
    @ObservationIgnored fileprivate var lastTap = Date.distantPast
    /// One app per tap or load of the user's: a page looping an Always Open link would throw them out of Fir each time.
    @ObservationIgnored fileprivate var mayOpenAppUnasked = true
    /// The site a tapped link was on, until its page commits or 5 s pass, so the redirects of the tap count too.
    @ObservationIgnored fileprivate var linkSite: String?
    /// The tap `linkSite` was set for.
    @ObservationIgnored private var linkTap = Date.distantPast
    /// A page looping a link stacked its questions, and the ones below still asked after an answer.
    @ObservationIgnored private var asksToOpenApp = false
    /// iOS reclaimed this hidden tab's page; it reloads when next shown.
    @ObservationIgnored private var needsReload = false
    /// The window came from a subframe, which may not open other apps; over once it has a page.
    @ObservationIgnored var openedBySubframe = false
    /// The tab whose page opened this window, to return to when the page closes it.
    @ObservationIgnored var openerID: BrowserTab.ID?
    /// Translated in place; a new document ends it, a change of address within the page doesn't.
    var isTranslated = false
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    /// What the last few pages in this tab's history looked like when left, for the swipe between them.
    @ObservationIgnored let pageImages: NSCache<WKBackForwardListItem, UIImage> = {
        let cache = NSCache<WKBackForwardListItem, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    /// Keeps the page being left, as WebKit does for its own edge swipe. Only the experimental swipe
    /// uses it. At half width: it is only seen moving, and a full one is about 12 MB.
    func rememberPage() async {
        guard SwipeAnywhere.isEnabled, let item = webView.backForwardList.currentItem, webView.bounds.width > 0 else { return }
        let config = WKSnapshotConfiguration()
        config.afterScreenUpdates = false
        config.snapshotWidth = NSNumber(value: Double(webView.bounds.width / 2))
        if let image = try? await webView.takeSnapshot(configuration: config) { pageImages.setObject(image, forKey: item) }
    }
    /// The page as it looks now, for a closing page to fly off with. Kept in memory only.
    func pageSnapshot() async -> UIImage? {
        guard let webView = loadedWebView, webView.bounds.width > 0 else { return nil }
        let config = WKSnapshotConfiguration()
        config.afterScreenUpdates = false
        guard let image = try? await webView.takeSnapshot(configuration: config), !Self.isBlank(image) else { return nil }
        return image
    }

    /// When the tab was last in front, for archiving and clearing unused tabs.
    @ObservationIgnored var lastViewed = Date.now
    /// A page can also move on out of sight.
    @ObservationIgnored fileprivate(set) var lastCommit = Date.distantPast
    /// Kept at the front of the deck and never archived, as Zen's pinned tabs are.
    var isPinned = false
    /// The Zen records this tab's pin and "Add to Essentials" uploaded; nil when kept on this iPhone only.
    @ObservationIgnored var zenPinID: String?
    var zenEssentialID: String?
    /// Stands for a tab of a Zen folder (its record is `zenPinID`): Fir adds and drops it as Zen does,
    /// and closing it only unloads it, as closing a pinned tab does in Zen.
    private(set) var fromZenFolder = false
    /// Opens windows the page asks for (target=_blank, window.open) as tabs.
    @ObservationIgnored weak var model: BrowserModel?

    init(url: URL? = nil, spaceID: String? = nil, dataStore: WKWebsiteDataStore = .default()) {
        let url = url.flatMap { Self.isLoadable($0) ? $0 : nil }
        id = UUID()
        self.spaceID = spaceID
        restoredTitle = nil
        requestedURL = url
        loadedWebView = Self.makeWebView(dataStore: dataStore)
        holdsPage = true
        super.init()
        observe()
        if let url { webView.load(URLRequest(url: url)) }
    }

    /// A window the page opened: WebKit hands over the configuration it must be created with.
    init(popupWith configuration: WKWebViewConfiguration, spaceID: String?) {
        id = UUID()
        self.spaceID = spaceID
        restoredTitle = nil
        // Its own scripts and rules: with its opener's, each page's load switched blocking on the other.
        configuration.userContentController = WKUserContentController()
        loadedWebView = Self.makeWebView(configuration)
        holdsPage = true
        super.init()
        observe()
    }

    init(restoring saved: SessionStore.Tab) {
        id = saved.id
        spaceID = saved.spaceID
        pendingURL = saved.url
        restoredTitle = saved.title
        lastViewed = saved.lastViewed ?? .now
        isPinned = saved.pinned ?? false
        zenPinID = saved.zenPinID
        zenEssentialID = saved.zenEssentialID
        fromZenFolder = saved.zenFolder ?? false
        localFolderID = saved.localFolder
        localPinID = saved.localPin
        tileID = saved.tile
        unloadedHistory = saved.history
        super.init()
        snapshot = SessionStore.loadSnapshot(for: saved.id)
        snapshotURL = url
    }

    /// A Zen folder's tab, unloaded until first shown, like a tab restored at launch.
    /// `id` is kept when one replaces its own unloaded tab, so the deck doesn't take it for a new card.
    init(zenFolderTab zenTab: ZenWorkspaces.Tab, url: URL, spaceID: String, id: UUID = UUID()) {
        self.id = id
        self.spaceID = spaceID
        pendingURL = url
        restoredTitle = zenTab.title
        isPinned = true
        zenPinID = zenTab.id
        fromZenFolder = true
        super.init()
    }

    /// Opened at some point, not just standing in for its Zen folder tab.
    var wasOpened: Bool { pendingURL == nil || snapshot != nil }
    /// A Zen folder's tab nobody has opened here: never the next tab to show, as that would load its page unasked.
    var isStandIn: Bool { fromZenFolder && !wasOpened }

    /// Into a Zen workspace, from this iPhone's own tabs: both use the default data store, so the page stays.
    func move(to space: String?) { spaceID = space }

    /// Its folder is gone from Zen while it is in front: it stays, as an ordinary tab. Pinned only if Zen still
    /// pins it: Unpin would delete a record that is no longer this tab's.
    func leaveZenFolder(stillPinned: Bool = false) {
        fromZenFolder = false
        guard !stillPinned else { return }
        zenPinID = nil
        isPinned = false
    }

    /// Put in a Zen folder as the tab record `id`, pinned there as Zen's folder tabs are.
    func joinZenFolder(as id: String) {
        zenPinID = id
        isPinned = true
        fromZenFolder = true
    }

    /// Private tabs leave nothing on disk: not their session, snapshots or site icons.
    var isPrivate: Bool { spaceID == BrowserModel.privateSpace }

    private static func makeWebView(dataStore: WKWebsiteDataStore) -> PageWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = dataStore
        config.applicationNameForUserAgent = userAgentSuffix
        // Extensions never see private tabs.
        if dataStore.isPersistent { config.webExtensionController = ExtensionManager.shared.controller }
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        return makeWebView(config)
    }

    private static func makeWebView(_ config: WKWebViewConfiguration) -> PageWebView {
        config.userContentController.addUserScript(Self.pictureInPictureReturn)
        config.userContentController.addUserScript(Self.pressedLink)
        let webView = PageWebView(frame: .zero, configuration: config)
        ContentBlocker.shared.attach(webView)
        PasswordAutofill.shared.attach(webView)
        CameraClearance.shared.attach(webView)
        return configure(webView)
    }

    /// Shaped like Edge on iOS. Without `Safari/` sites take Fir for an app's embedded view; a bare Safari
    /// string lacks Safari's page globals. X bounces both to Safari.
    static let userAgentSuffix = "\(versionTokens) Mobile/15E148 Safari/604.1"
    static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) \(versionTokens) Safari/605.1.15"
    private static let versionTokens: String = {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let app = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        return "Version/\(os.majorVersion).\(os.minorVersion) Fir/\(app)"
    }()

    /// A video that went picture in picture comes back into the page when the page shows again, as in
    /// Safari; WebKit leaves that to the app. In every frame, so embedded players come back too.
    static let pictureInPictureReturn = WKUserScript(source: """
        document.addEventListener('visibilitychange', () => {
          if (document.visibilityState !== 'visible') return;
          for (const video of document.querySelectorAll('video')) {
            if (video.webkitPresentationMode === 'picture-in-picture') video.webkitSetPresentationMode('inline');
          }
          if (document.pictureInPictureElement) document.exitPictureInPicture().catch(() => {});
        });
        """, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .defaultClient)

    /// Notes the picture and link under the user's last press, out of the page's reach, so Save Image saves what was pressed.
    static let pressedLink = WKUserScript(source: """
        addEventListener('pointerdown', event => {
          if (!event.isTrusted) return;
          const target = event.target instanceof Element ? event.target : null;
          window.firPressed = { link: target?.closest('a[href]'), img: target?.closest('img'), at: event.timeStamp };
        }, { capture: true, passive: true });
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient)

    private static func configure(_ webView: PageWebView) -> PageWebView {
        webView.allowsBackForwardNavigationGestures = true
        SwipeAnywhere.attach(to: webView)
        webView.isFindInteractionEnabled = true
        // Insets are set explicitly as obscured insets (see WebHost); no automatic adjustment on top.
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        return webView
    }

    private func observe() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        applyPullSetting()
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        webView.addGestureRecognizer(tap)
        let watch = PressWatch(target: nil, action: nil)
        watch.delegate = self
        watch.onDown = { [weak self] in self?.holdStarted() }
        watch.onRelease = { [weak self] in self?.holdEnded() }
        webView.addGestureRecognizer(watch)
        pressWatch = watch
        webView.scrollView.panGestureRecognizer.addTarget(self, action: #selector(panChanged(_:)))
        observations = [
            webView.observe(\.url) { [weak self] web, _ in
                MainActor.assumeIsolated {
                    // A cross-origin URL may still be loading under the old page, which could fake it; didCommit sets it.
                    guard let self, Self.sameOrigin(self.pageURL, web.url) else { return }
                    self.pageURL = web.url
                    ExtensionManager.shared.tabChanged(self, .URL)
                }
            },
            webView.observe(\.title) { [weak self] web, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.pageTitle = web.title ?? ""
                    ExtensionManager.shared.tabChanged(self, .title)
                }
            },
            webView.observe(\.isLoading) { [weak self] web, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.isLoading = web.isLoading
                    ExtensionManager.shared.tabChanged(self, .loading)
                }
            },
            webView.observe(\.underPageBackgroundColor, options: [.initial]) { [weak self] web, _ in
                MainActor.assumeIsolated {
                    web.backgroundColor = web.underPageBackgroundColor
                    self?.pageBackground = web.underPageBackgroundColor
                }
            },
            webView.observe(\.themeColor, options: [.initial]) { [weak self] web, _ in
                MainActor.assumeIsolated { self?.pageThemeColor = web.themeColor }
            },
            webView.observe(\.estimatedProgress) { [weak self] web, _ in
                MainActor.assumeIsolated { self?.estimatedProgress = web.estimatedProgress }
            },
            webView.observe(\.canGoBack) { [weak self] web, _ in MainActor.assumeIsolated { self?.canGoBack = web.canGoBack } },
            webView.observe(\.canGoForward) { [weak self] web, _ in
                MainActor.assumeIsolated { self?.canGoForward = web.canGoForward }
            },
            webView.observe(\.isFinding, options: [.initial]) { [weak self] web, _ in
                MainActor.assumeIsolated { self?.isFinding = web.isFinding }
            },
            webView.scrollView.observe(\.contentOffset) { [weak self] scroll, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    let end = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
                    let atEnd = scroll.contentSize.height > scroll.bounds.height && scroll.contentOffset.y >= end - 2
                    if atEnd != self.scrolledToEnd { self.scrolledToEnd = atEnd }
                    self.scrollY = scroll.contentOffset.y + scroll.adjustedContentInset.top
                    self.scheduleIdleSnapshot()
                }
            },
        ]
    }

    @objc private func panChanged(_ pan: UIPanGestureRecognizer) {
        // Scrolling under the saved snapshot moved a page nobody could see.
        if pan.state == .began, !hasPainted { hasPainted = true }
        let touching = pan.state == .began || pan.state == .changed
        if touching != isTouching { isTouching = touching }
        trackPull(pan)
    }

    /// The pull-down actions replace the system pull to refresh while their setting is on.
    func applyPullSetting() {
        guard let scroll = existingWebView?.scrollView else { return }
        let actions = Self.pullActionsEnabled
        if actions {
            // Short pages bounce too, as they did with the refresh control.
            scroll.alwaysBounceVertical = true
            scroll.refreshControl = nil
        } else if scroll.refreshControl == nil {
            let refresh = UIRefreshControl()
            refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
            scroll.refreshControl = refresh
        }
    }

    /// The pan's own location locks to the vertical axis; the touch still moves sideways.
    /// Window points, since the page view moves the web view.
    private func finger(_ pan: UIPanGestureRecognizer) -> CGPoint {
        pan.numberOfTouches > 0 ? pan.location(ofTouch: 0, in: nil) : pan.location(in: nil)
    }

    private func trackPull(_ pan: UIPanGestureRecognizer) {
        guard let scroll = pan.view as? UIScrollView else { return }
        let top = -scroll.adjustedContentInset.top
        switch pan.state {
        case .began:
            // A release no page view took is stale by the next pull.
            if pullRelease != nil { pullRelease = nil }
            // Scrolling up into the top bounce is no pull: it must start there.
            pullStart = Self.pullActionsEnabled && pan.numberOfTouches == 1 && scroll.contentOffset.y <= top + 1 ? finger(pan) : nil
        case .changed:
            guard let pullStart else { return }
            // A pinch, or a second finger, is no pull: touch 0 would jump between fingers.
            guard pan.numberOfTouches == 1, !scroll.isZooming else {
                self.pullStart = nil
                if pull != nil { pull = nil }
                return
            }
            let point = finger(pan)
            let dy = point.y - pullStart.y
            guard dy > 0 else {
                if pull != nil { pull = nil }
                return
            }
            // The page view moves the whole page instead, fixed headers too: they stay put in a bounce.
            scroll.contentOffset.y = top
            // Rubber-banded like a scroll view's bounce.
            let height = max(scroll.bounds.height, 1)
            let distance = (1 - 1 / (dy * 0.55 / height + 1)) * height
            // One step per 60 pt sideways, with 12 pt to spare so a wobble doesn't flip it.
            let step: CGFloat = 60
            let dx = point.x - pullStart.x
            var pick = pull?.pick ?? .reload
            if abs(dx - CGFloat(pick.rawValue) * step) > step / 2 + 12 {
                pick = PullAction(rawValue: Int(max(-1, min(1, (dx / step).rounded())))) ?? .reload
            }
            let new = Pull(distance: distance, pick: pick)
            if new != pull { pull = new }
        default:
            // A tab switched away mid-pull must not act when it comes back.
            if pan.state == .ended, inFront, let pull, pull.armed {
                pullRelease = PullRelease(action: pull.pick, distance: pull.distance)
            }
            // Stops the bounce the scroll view starts from the finger's speed.
            if pull != nil { scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: top), animated: false) }
            pullStart = nil
            if pull != nil { pull = nil }
        }
    }

    var url: URL? { pageURL ?? pendingURL ?? requestedURL }

    /// A tile or pin leads back to this tab, so it keeps to its site: a page on another site opens beside it.
    func keepsToSite(leaving target: URL) -> Bool {
        let tileKept = tileID.map { model?.zenTileIDs?.contains($0) ?? true } ?? false
        guard !isPrivate, tileKept || zenEssentialID != nil || !fromZenFolder && zenPinID != nil || localPinID != nil,
              ["http", "https"].contains(target.scheme?.lowercased()),
              let here = url?.registrableDomain, let there = target.registrableDomain else { return false }
        return here != there
    }

    /// Scheme, host and port, with default ports filled in.
    nonisolated static func sameOrigin(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b, let scheme = a.scheme?.lowercased(), scheme == b.scheme?.lowercased() else { return false }
        func port(_ url: URL) -> Int? { url.port ?? ["http": 80, "https": 443][scheme] }
        return a.host()?.lowercased() == b.host()?.lowercased() && port(a) == port(b)
    }

    var title: String {
        if !pageTitle.isEmpty { return pageTitle }
        if pageURL == nil, let restoredTitle, !restoredTitle.isEmpty { return restoredTitle }
        return url?.host() ?? String(localized: "New Tab")
    }

    /// Addresses only a page may reach: from a tab of Zen's or a link in Reader they would run as a page.
    private static func isLoadable(_ url: URL) -> Bool {
        !["about", "data", "blob", "file", "javascript"].contains(url.scheme?.lowercased() ?? "")
    }

    @objc private func tapped() {
        lastTap = .now
        mayOpenAppUnasked = true
    }

    /// One tap can open several tabs: they share its one open.
    fileprivate func takeUnaskedOpen(from opener: BrowserTab) {
        mayOpenAppUnasked = opener.mayOpenAppUnasked
        opener.mayOpenAppUnasked = false
        linkSite = opener.linkSite
        linkTap = opener.linkTap
        opener.linkSite = nil
    }

    func stopUpgrade() {
        upgradeTimeout?.cancel()
        upgradeTimeout = nil
        upgradedFrom = nil
        upgradeNavigation = nil
        askedPlainAgain = false
        upgradesInARow = 0
    }

    /// The upgraded site sent the load on to another one: no question about it, but the rounds still count.
    private func leaveUpgradedSite() {
        let rounds = upgradesInARow
        stopUpgrade()
        upgradesInARow = rounds
    }

    /// Hidden and locked tabs stay quiet.
    /// Under the link sheet the tab is covered: its alerts would show over another site's page.
    private var inFront: Bool {
        model?.selectedID == id && model?.sheetPages.isEmpty == true && !(isPrivate && model?.privateLocked == true)
    }
    /// The top page of the link sheet asks as the tab in front does; the camera and microphone stay refused.
    private var showsDialogs: Bool {
        inFront || model?.sheetPages.last?.tab === self && !(isPrivate && model?.privateLocked == true)
    }

    /// A page gets a few dialogs per load: `while (true) alert(1)` traps the app.
    fileprivate func mayShowDialog() -> Bool {
        guard showsDialogs, dialogsThisPage < 5 else { return false }
        dialogsThisPage += 1
        return true
    }

    private func dialogHost(_ frame: WKFrameInfo) -> String {
        frame.securityOrigin.host.isEmpty ? pageURL?.host() ?? "" : frame.securityOrigin.host
    }

    /// A page that never loaded has nothing for WebKit to reload.
    func reload() {
        mayOpenAppUnasked = true
        if pageURL == nil, let url { load(url) } else { webView.reload() }
    }

    func retryFailedLoad() {
        guard let failure = loadFailure, let url = failure.url else { return }
        // Another site retries in a new tab, so this tile's tab shows its own page again.
        let handedOff = keepsToSite(leaving: url)
        load(url, retrying: true)
        // Kept until the retry commits or fails: cleared at once, the blank page flashed between tries.
        loadFailure = handedOff ? nil : failure
    }

    func dismissLoadFailure() { loadFailure = nil }

    /// `byUser` is false for an add-on's load, which gets no new open of another app without a question.
    func load(_ url: URL, byUser: Bool = true, retrying: Bool = false) {
        guard Self.isLoadable(url) else { return }
        if keepsToSite(leaving: url), let model {
            model.open(url, in: spaceID, openedBy: byUser ? nil : self)
            return
        }
        // Its opener can still write to a window with no page yet, under the address typed here.
        if byUser, !retrying, openerID != nil, pageURL == nil, let model, model.tabs.contains(where: { $0 === self }) {
            model.replacePopup(self, with: url)
            return
        }
        stopUpgrade()
        loadFailure = nil
        if byUser {
            mayOpenAppUnasked = true
            dialogsThisPage = 0
        }
        linkSite = nil
        linkTap = lastTap
        requestedURL = url
        pendingURL = nil
        unloadedHistory = nil
        // Restored but never shown, say offline: loading the address would add an entry and drop Forward.
        if pageURL == nil, webView.backForwardList.currentItem?.url == url {
            // A reload does nothing before the first page.
            webView.interactionState = webView.interactionState
            return
        }
        reloadsOnCommit = false
        webView.load(URLRequest(url: url))
    }

    func loadIfNeeded() {
        // The page comes back by itself, so it asks before leaving Fir: at launch it would throw the user out at once.
        if needsReload || pendingURL != nil { mayOpenAppUnasked = false }
        if needsReload {
            needsReload = false
            webView.reload()
            return
        }
        guard let pendingURL, Self.isLoadable(pendingURL) else { return }
        // Kept until the load commits: a failed or slow one otherwise left the tab with no address at all.
        requestedURL = pendingURL
        self.pendingURL = nil
        if let history = unloadedHistory {
            unloadedHistory = nil
            webView.interactionState = history
            // Unreadable, say after an iOS update, or another page's: the address loads.
            if webView.backForwardList.currentItem?.url == pendingURL {
                // WebKit shows its cached copy, however old. A reload would send a form again.
                reloadsOnCommit = !historyStaysOffDisk
                return
            }
        }
        webView.load(URLRequest(url: pendingURL))
    }

    /// Back and Forward of a tab restored at launch or unloaded by the user, until it is opened again.
    @ObservationIgnored private var unloadedHistory: Any?
    /// The list holds what may not be written: pages cleared from or never added to History, or a sent form,
    /// which WebKit keeps with its passwords. WebKit can't drop single entries.
    @ObservationIgnored private var historyStaysOffDisk = false
    /// The main frame is sending a form.
    @ObservationIgnored private var sendsForm = false
    /// WebKit asked for a plain load as part of a form: a redirect, or another form that may yet be refused.
    @ObservationIgnored private var formTurnsPlain = false
    @ObservationIgnored private var reloadsOnCommit = false
    private var remembersHistory: Bool { UserDefaults.standard.bool(forKey: SettingsKey.rememberHistory, default: true) }

    /// Back and Forward for the session file.
    var savedHistory: Data? {
        guard !isPrivate, !historyStaysOffDisk, !sendsForm, remembersHistory else { return nil }
        let live = loadedWebView.flatMap { $0.backForwardList.currentItem == nil ? nil : $0.interactionState }
        // Pages can put data of their own into history entries, and the file is written on every save.
        guard let data = (unloadedHistory ?? live) as? Data, data.count <= 256 * 1024 else { return nil }
        return data
    }

    /// An unopened tab's list is WebKit's data, which holds its addresses as plain text.
    func historyHolds(_ url: URL) -> Bool {
        if let data = unloadedHistory as? Data { return data.range(of: Data(url.absoluteString.utf8)) != nil }
        guard let list = loadedWebView?.backForwardList else { return false }
        return (list.backList + list.forwardList + [list.currentItem].compactMap(\.self)).contains { $0.url == url }
    }

    func forgetHistory() {
        unloadedHistory = nil
        historyStaysOffDisk = loadedWebView != nil
    }

    /// Holds a page that can load again from its address. Private tabs never unload: a new view would leave their store.
    /// Without a picture the card would go blank and the tab would read as never opened.
    /// `pendingURL` is observed and `loadedWebView` is not: reading it first lets menus see an unload.
    var canUnload: Bool {
        !isPrivate && pendingURL == nil && loadedWebView != nil && snapshot != nil && url.map(Self.isLoadable) == true
    }

    /// Drops the page from memory and keeps the card: id, title, address and picture stay.
    func unload() {
        guard canUnload, let view = loadedWebView, let address = url else { return }
        // A page that never committed has no history to restore, only its address to load.
        unloadedHistory = view.backForwardList.currentItem == nil ? nil : view.interactionState
        observations.forEach { $0.invalidate() }
        observations = []
        stopUpgrade()
        idleSnapshot?.cancel()
        idleSnapshot = nil
        view.stopLoading()
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.scrollView.refreshControl = nil
        view.scrollView.panGestureRecognizer.removeTarget(self, action: #selector(panChanged(_:)))
        view.removeFromSuperview()
        loadedWebView = nil
        pageImages.removeAllObjects()
        pendingURL = address
        needsReload = false
        hasPainted = false
        isLoading = false
        estimatedProgress = 0
        canGoBack = false
        canGoForward = false
        isTouching = false
        pull = nil
        pullRelease = nil
        isTranslated = false
        isReaderable = false
        ExtensionManager.shared.tabChanged(self, .loading)
    }

    /// What transitions animate in place of the live page: a copy of what is on screen right now, made
    /// by the render server. Instant; rasterizing the page here cost 30-45 ms, five frames at 120 Hz.
    func liveSnapshot() -> UIView? {
        guard webView.window != nil, !webView.isHidden, webView.bounds.width > 0, url != nil else { return nil }
        return webView.snapshotView(afterScreenUpdates: false)
    }

    @ObservationIgnored private var idleSnapshot: Task<Void, Never>?

    /// Keeps the saved image current after scrolling, for a quit without a transition. Waits for idle:
    /// starting a snapshot costs the main thread about 15 ms, two frames at 120 Hz.
    private func scheduleIdleSnapshot() {
        idleSnapshot?.cancel()
        idleSnapshot = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled, let self else { return }
            idleSnapshot = nil
            guard webView.window != nil, !webView.isHidden else { return }
            refreshSnapshot()
        }
    }

    /// Like Safari, a page leaving the screen stops its momentum; otherwise it scrolled on under the
    /// deck and reopened somewhere other than its card. A bounce settles at the edge.
    func stopScrolling() {
        let scroll = webView.scrollView
        guard scroll.isDecelerating else { return }
        let top = -scroll.adjustedContentInset.top
        let bottom = max(top, scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom)
        let y = min(max(scroll.contentOffset.y, top), bottom)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
    }

    /// One colour edge to edge, or transparent: shrunk to 16x16, no pixel differs from the first.
    /// A real page differs somewhere; text alone shifts its cells by several levels.
    nonisolated static func isBlank(_ image: UIImage) -> Bool {
        guard let cgImage = image.cgImage else { return true }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
        if stride(from: 3, to: pixels.count, by: 4).allSatisfy({ pixels[$0] == 0 }) { return true }
        let first = pixels.prefix(4)
        return stride(from: 0, to: pixels.count, by: 4).allSatisfy { i in
            zip(pixels[i..<i + 4], first).allSatisfy { abs(Int($0) - Int($1)) < 3 }
        }
    }

    /// Snapshots asked for, and the one shown: a check finishing late must not bring back an older picture.
    @ObservationIgnored private var snapshotCount = 0
    @ObservationIgnored private var shownSnapshot = 0

    /// Refreshes the deck card's image. Only taking it is left to the main thread: checking it there cost
    /// up to 14 ms on the phone, in the middle of a transition.
    func refreshSnapshot() {
        idleSnapshot?.cancel()
        idleSnapshot = nil
        // An unloaded tab keeps its last picture; asking `webView` here would make a new, blank one.
        guard let webView = loadedWebView, webView.bounds.width > 0, url != nil else { return }
        let config = WKSnapshotConfiguration()
        config.rect = webView.bounds
        config.afterScreenUpdates = false
        config.snapshotWidth = NSNumber(value: Double(webView.bounds.width))
        snapshotCount += 1
        let count = snapshotCount
        let page = pageURL
        webView.takeSnapshot(with: config) { [weak self] image, _ in
            guard let image else { return }
            Task {
                // On the phone WebKit sometimes hands back only the page's background, which turned the
                // card black or white; the last good image stays instead.
                let blank = await Task.detached(priority: .userInitiated) { Self.isBlank(image) }.value
                guard let self, !blank, count > self.shownSnapshot else { return }
                self.shownSnapshot = count
                self.snapshot = image
                self.snapshotURL = page
                // Only a listed tab keeps its picture on disk: a sheet page, open or dropped, would orphan it.
                guard !self.isPrivate, self.model?.tabs.contains(where: { $0 === self }) == true else { return }
                SessionStore.saveSnapshot(image, for: self.id)
            }
        }
    }
}

extension BrowserTab: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // The link sheet has no tabs of its own: a new window's link opens in place, as glances did.
        if model?.isSheetPage(self) == true {
            // Never a blank or script-made page: loaded from here it would take the sheet's page away or lose its site.
            if navigationAction.targetFrame == nil, navigationAction.sourceFrame.isMainFrame,
               let url = navigationAction.request.url, url.scheme != nil, Self.isLoadable(url) { webView.load(navigationAction.request) }
            return nil
        }
        return model?.openPopup(from: self, configuration: configuration, bySubframe: !navigationAction.sourceFrame.isMainFrame)
    }

    /// Hidden and locked tabs get a no, the tab in front WebKit's prompt; a call's repeated asks spend no dialog budget.
    func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin,
                 initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        inFront ? .prompt : .deny
    }

    /// A long press on a link opens it in the link sheet at once; the sheet's own menu holds the link actions.
    func webView(_ webView: WKWebView, contextMenuConfigurationFor elementInfo: WKContextMenuElementInfo)
        async -> UIContextMenuConfiguration? {
        // Web links only: another scheme loaded from the app would skip the main-frame rule for other apps.
        guard let url = elementInfo.linkURL, ["http", "https"].contains(url.scheme?.lowercased()), let model else { return nil }
        let page = pageURL
        let lookup = Task { [weak self] in await self?.pressedImage(url) }
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        if phone, let pressWatch {
            // The menu is asked for ~180 ms in, long before Safari's preview: wait as long as Safari, or a held tap opened the sheet.
            try? await Task.sleep(until: pressWatch.downAt + BrowserModel.linkHold + .milliseconds(50), clock: .continuous)
            // A started peek counts as held: presenting it cancels the page's touch.
            guard pressWatch.isStill || (model.linkPeek != .none && !pressWatch.lifted) else { return nil }
        }
        let open = { [weak self] in
            // On iPad this runs at lift: the tab may have been left or its private space locked meanwhile.
            guard let self, !(isPrivate && model.privateLocked), model.selected === self || model.isSheetPage(self) else { return }
            let tab = model.sheetTab(url, in: spaceID)
            model.glance(tab, from: self)
            Task { if let image = await lookup.value { tab.linkImage = LinkImage(url: image, page: page) } }
        }
        if model.linkPeek == .none, phone, model.selected === self, model.sheetPages.isEmpty {
            // The hold's own peek missed on a phone, and the sheet sprang up at once: it peeks briefly now instead.
            model.linkPeekRisen = .now + BrowserModel.lateLinkPeekRise
            withAnimation(.easeOut(duration: BrowserModel.lateLinkPeekRise / .seconds(1))) { model.linkPeek = .rising }
        }
        // On iPad a held link may become a drag: the glance waits for the finger to lift where it went down.
        if UIDevice.current.userInterfaceIdiom == .pad, let pressWatch, pressWatch.isDown {
            pressWatch.onLift = open
        } else if model.linkPeek == .rising {
            // The sheet follows the peek once it has risen, so the hold reads as one motion.
            model.linkPeek = .opening
            Task {
                try? await Task.sleep(until: model.linkPeekRisen, clock: .continuous)
                // A lift while it peeked dropped it: the link stays unopened.
                guard model.linkPeek == .opening else { return }
                open()
                if model.linkPeek == .opening { withAnimation(.snappy(duration: 0.25)) { model.linkPeek = .none } }
            }
        } else {
            open()
        }
        // No preview and no items: UIKit shows nothing, where nil would bring back WebKit's own menu.
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
    }

    /// On iPhone a still hold on a web link makes the sheet peek, so the long press reads as opening it.
    private func holdStarted() {
        holdTask?.cancel()
        guard UIDevice.current.userInterfaceIdiom == .phone, let model, model.selected === self, model.sheetPages.isEmpty else { return }
        holdTask = Task { [weak self] in
            guard let self else { return }
            // Asked at once: the touch reached the page before this, and a long press stalls later scripts.
            // Only this press: a frame's press leaves the last main-frame one behind, and the query may beat the event.
            let script = "const p = window.firPressed; return p && performance.now() - p.at < 500 ? p.link?.href ?? null : null"
            let href = try? await webView.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
            // Taps and scrolls end sooner, so they never show it.
            if let pressWatch { try? await Task.sleep(until: pressWatch.downAt + BrowserModel.linkHold, clock: .continuous) }
            guard !Task.isCancelled, pressWatch?.isStill == true, let href, let scheme = URL(string: href)?.scheme?.lowercased(),
                  ["http", "https"].contains(scheme) else { return }
            model.linkPeekRisen = .now + BrowserModel.linkPeekRise
            withAnimation(.easeInOut(duration: BrowserModel.linkPeekRise / .seconds(1))) { model.linkPeek = .rising }
        }
    }

    private func holdEnded() {
        holdTask?.cancel()
        holdTask = nil
        guard let model else { return }
        // Lifted before the sheet grew: it slides back down, as a hold let go early.
        if model.linkPeek == .opening, pressWatch?.lifted == true {
            return withAnimation(.snappy(duration: 0.25)) { model.linkPeek = .none }
        }
        guard model.linkPeek == .rising else { return }
        // The long press cancels the touch a moment before the glance opens: it may still take the peek over.
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard model.linkPeek == .rising else { return }
            withAnimation(.snappy(duration: 0.25)) { model.linkPeek = .none }
        }
    }

    /// The image inside the pressed link; nil for text links and links in frames.
    private func pressedImage(_ url: URL) async -> URL? {
        let script = """
            const pressed = window.firPressed;
            if (!pressed?.img || pressed.link?.href !== href || !pressed.link.contains(pressed.img)) return null;
            const src = pressed.img.currentSrc || pressed.img.src;
            return src && src.length <= 500000 ? src : null;
            """
        let found = try? await webView.callAsyncJavaScript(script, arguments: ["href": url.absoluteString], in: nil,
                                                           contentWorld: .defaultClient)
        guard let image = (found as? String).flatMap(URL.init(string:)),
              ImageSaver.schemes.contains(image.scheme?.lowercased() ?? "") else { return nil }
        return image
    }

    func webViewDidClose(_ webView: WKWebView) {
        guard let model else { return }
        if let depth = model.sheetPages.firstIndex(where: { $0.tab === self }) { return model.closeSheetPages(from: depth) }
        // A dropped sheet page closing itself must leave nothing in Recently Closed.
        guard model.tabs.contains(where: { $0 === self }) else { return }
        model.closeFromPage(self)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async {
        guard mayShowDialog() else { return }
        await PageDialog.present(message, host: dialogHost(frame), cancel: nil)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async -> Bool {
        guard mayShowDialog() else { return false }
        return await PageDialog.present(message, host: dialogHost(frame), cancel: String(localized: "Cancel")) != nil
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo) async -> String? {
        guard mayShowDialog() else { return nil }
        return await PageDialog.present(prompt, host: dialogHost(frame), cancel: String(localized: "Cancel"), field: defaultText ?? "")
    }
}

extension BrowserTab {
    /// The site's page zoom, as Safari's: the page lays out wider and is scaled to fit. `changed`: also restores a page
    /// set back to 100%.
    func applyPageZoom(changed: Bool) {
        let percent = Int((SiteSettings.shared.entry(for: pageURL, isPrivate: isPrivate).zoom * 100).rounded())
        guard changed || percent != 100, let webView = existingWebView else { return }
        Task {
            _ = try? await webView.callAsyncJavaScript(Self.pageZoomScript, arguments: ["percent": percent],
                                                       contentWorld: .defaultClient)
        }
    }

    /// Through the viewport tag. pageZoom is CSS zoom on iOS and kept the layout width; text-size-adjust on a phone
    /// shrank em-sized text again at every level.
    static let pageZoomScript = """
        const z = window.firZoom ??= {};
        z.scale = percent / 100;
        const apply = () => {
          if (!z.read) {
            // The page's own tag and layout width, before any change; no tag means the 980 px desktop layout.
            z.read = true;
            z.page = document.querySelector('meta[name=viewport]');
            z.original = z.page?.content;
            z.fixed = z.page && /device-width/.test(z.page.content) ? 0 : document.documentElement.clientWidth;
          }
          if (z.scale === 1) {
            if (z.page) write(z.page, z.original); else z.own?.remove();
            return;
          }
          if (!z.page && !z.own) z.own = Object.assign(document.createElement('meta'), { name: 'viewport' });
          const meta = z.page ?? z.own;
          if (!meta.isConnected) document.head.append(meta);
          // The view's width in CSS pixels; stays put while the user pinches, changes on rotation.
          z.device = visualViewport.width * visualViewport.scale;
          const layout = z.fixed || z.device;
          const fit = (z.device / layout * z.scale).toFixed(4);
          // The page's own limits, such as user-scalable=no on a map, stay.
          const kept = (z.original ?? '').split(',').map(s => s.trim())
            .filter(s => s && !/^(width|initial-scale|minimum-scale)\\s*=/.test(s));
          write(meta, [`width=${Math.round(layout / z.scale)}`, `initial-scale=${fit}`, `minimum-scale=${fit}`, ...kept].join(', '));
        };
        // Rewriting an unchanged tag can snap the page back to its initial scale mid-pinch.
        const write = (meta, content) => {
          if (meta.content === content) return;
          z.written = content;
          meta.content = content;
        };
        if (!z.listening) {
          z.listening = true;
          visualViewport.addEventListener('resize', () => {
            if (z.scale !== 1 && Math.abs(visualViewport.width * visualViewport.scale - z.device) > 1) apply();
          });
          // A page that rewrites its tag later, as single-page apps do, gets it as its new original.
          new MutationObserver(() => {
            // Fir's own tag is known by reference: a marker on it would tell the page it runs in Fir.
            const page = [...document.querySelectorAll('meta[name=viewport]')].find(m => m !== z.own);
            if (!z.read || z.scale === 1 || !page || (page === z.page && page.content === z.written)) return;
            z.page = page;
            z.original = page.content;
            if (/device-width/.test(page.content)) z.fixed = 0;
            z.own?.remove();
            z.own = null;
            apply();
          }).observe(document, { subtree: true, childList: true, attributes: true, attributeFilter: ['content'] });
        }
        // Before the parser reaches the page's own tag, a tag added here would lose to it.
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', apply, { once: true });
        else apply();
        """

    /// Also run after in-page navigation: sites like meduza.io open articles without loading a page.
    func checkReaderable() async {
        isReaderable = (try? await webView.evaluateJavaScript(Self.readerableCheck)) as? Bool ?? false
    }

    /// Article test, stricter than Mozilla's isProbablyReaderable, which passed search results and short
    /// pages: one block must hold 1,200 characters in 3 real paragraphs. Paragraphs in an article or main
    /// element count even when folded away, as on mobile Wikipedia; search result pages never qualify.
    static let readerableCheck = """
        (() => {
          if (/[?&](q|query|search|text|p)=/.test(location.search)) return false;
          const blocks = new Map();
          for (const p of document.querySelectorAll('p')) {
            if (p.closest('nav, header, footer, aside, form, li')) continue;
            const main = p.closest('article, main, [role=main]');
            if (!main && !p.offsetParent) continue;
            const length = p.textContent.trim().length;
            if (length < 80) continue;
            const key = main || p.parentElement;
            const block = blocks.get(key) || { text: 0, count: 0 };
            block.text += length;
            block.count += 1;
            blocks.set(key, block);
          }
          for (const block of blocks.values()) {
            if (block.text >= 1200 && block.count >= 3) return true;
          }
          return false;
        })()
        """
}

extension BrowserTab: UIGestureRecognizerDelegate {
    /// The tap is only noted, beside whatever the web view does with it.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

extension BrowserTab: WKNavigationDelegate {
    /// Links to other apps (mail, phone, App Store) go to iOS, as in Safari; WebKit can't load them.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        if navigationAction.shouldPerformDownload {
            guard navigationAction.targetFrame?.isMainFrame != false,
                  await askToDownload(navigationAction.request.url?.lastPathComponent, from: navigationAction.request.url) else {
                if navigationAction.targetFrame != nil { closeUnusedWindow() }
                return (.cancel, preferences)
            }
            return (.download, preferences)
        }
        // No target frame is a new window: its own web view gets its own decision, so this tab is left alone.
        let isMainFrame = navigationAction.targetFrame?.isMainFrame == true
        // Only a tapped link opens beside, once per tap, so a script can't spawn tabs. Its redirect counts, also
        // after an HTTPS upgrade, which WebKit reports as .other.
        let tapped = navigationAction.navigationType == .linkActivated || upgradedFrom != nil
        // Before the question about another app, which can outlast the tap.
        let opensBeside = isMainFrame && tapped && inFront && Date.now.timeIntervalSince(lastTap) < 1
            && navigationAction.request.url.map(keepsToSite) == true
        if isMainFrame || navigationAction.targetFrame == nil, await handToApp(navigationAction) {
            if isMainFrame { closeUnusedWindow() }
            return (.cancel, preferences)
        }
        if opensBeside, let url = navigationAction.request.url, let model {
            lastTap = .distantPast
            stopUpgrade()
            model.open(url, in: spaceID)
            // A short link still reaches its app from there.
            model.selected.takeUnaskedOpen(from: self)
            return (.cancel, preferences)
        }
        if navigationAction.request.httpMethod != "GET" {
            // A frame's commit isn't reported, so its form counts at once.
            if isMainFrame {
                sendsForm = true
                formTurnsPlain = false
            } else if navigationAction.targetFrame != nil {
                historyStaysOffDisk = true
            }
        } else if isMainFrame, navigationAction.navigationType == .formSubmitted {
            formTurnsPlain = true
        }
        // Another page was asked for, so the wait for an upgraded one is over.
        if isMainFrame, navigationAction.navigationType != .other {
            stopUpgrade()
            await rememberPage()
        }
        if isMainFrame, let url = navigationAction.request.url {
            preferences.preferredContentMode = SiteSettings.shared.entry(for: url, isPrivate: isPrivate).desktop ? .desktop : .mobile
            if #available(iOS 27.0, *) {
                preferences.globalPrivacyControlEnabled = UserDefaults.standard.bool(forKey: SettingsKey.globalPrivacyControl, default: true)
            }
            if #available(iOS 26.4, *), isPrivate, UserDefaults.standard.bool(forKey: SettingsKey.hardenPrivateTabs) {
                preferences.securityRestrictionMode = .maximizeCompatibility
            }
        }
        if isMainFrame, let url = navigationAction.request.url, let secure = HTTPSOnly.upgrade(url) {
            // The site's own redirect back ends the upgrade, and its failure asks; a script asking again changes nothing.
            if upgradedFrom == url {
                askedPlainAgain = true
                return (.cancel, preferences)
            }
            // A form's data can't be sent again from here, so the original goes through or not at all.
            if navigationAction.request.httpMethod != "GET" {
                guard mayShowDialog(), await PageDialog.present(
                    String(localized: "This form will be sent over an insecure connection. Anything in it could be seen by others on the network."),
                    host: url.host() ?? "", cancel: String(localized: "Cancel"), confirm: String(localized: "Send")) != nil else { return (.cancel, preferences) }
                applySiteSettings(url)
                return (Self.allowInFir, preferences)
            }
            upgradesInARow += 1
            // No question about plain HTTP here: a page can go round by itself, and Continue would open another site.
            guard upgradesInARow <= 10 else {
                stopUpgrade()
                loadFailure = LoadFailure(url: url, message: String(localized: "This page keeps sending Fir back and forth and never opens."))
                return (.cancel, preferences)
            }
            upgradedFrom = url
            // The load a redirect came from may still fail, after this and before the new one starts.
            upgradeNavigation = nil
            askedPlainAgain = false
            Task { upgradeNavigation = webView.load(URLRequest(url: secure)) }
            // A site with nothing on port 443 never answers, and WebKit ignores the request's timeout.
            upgradeTimeout?.cancel()
            upgradeTimeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled, let self, upgradedFrom == url else { return }
                self.webView.stopLoading()
                await offerInsecure(url)
            }
            return (.cancel, preferences)
        }
        guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
              !["http", "https", "about", "data", "blob", "file", "javascript"].contains(scheme) else {
            // Only for a page about to load: a mail link or a refused one leaves this page's settings alone.
            if isMainFrame, let url = navigationAction.request.url { applySiteSettings(url) }
            return (Self.allowInFir, preferences)
        }
        // An add-on's pages open in its own sheet, never a tab, and no other app opens them.
        if scheme == "webkit-extension" { return (.cancel, preferences) }
        // Fir's own scheme is for its widget and share extension; a page could bounce a private tab's link through it.
        if scheme == "firbrowser" { return (.cancel, preferences) }
        // Only the page itself may hand off, whatever answer is saved.
        // No target frame is a new window, decided for the frame that opened it.
        // Optional: nil at runtime for a load the app started, whatever the API says.
        let source: WKFrameInfo? = navigationAction.sourceFrame
        guard !openedBySubframe, source?.isMainFrame != false, navigationAction.targetFrame?.isMainFrame ?? true else {
            return (.cancel, preferences)
        }
        // WebKit reports a scripted click as a link click too, so a real tap is checked as well.
        let justTapped = Date.now.timeIntervalSince(lastTap) < 1
        if isMainFrame { stopUpgrade() }
        // A new window has no page yet: the question names the site that opened it.
        let host = pageURL?.host() ?? source.map(dialogHost) ?? ""
        await openApp(url, scheme: scheme, host: host.isEmpty ? AppLinks.label(scheme) : host,
                      tapped: justTapped && navigationAction.navigationType == .linkActivated, justTapped: justTapped)
        if isMainFrame { closeUnusedWindow() }
        return (.cancel, preferences)
    }

    /// The site's own settings from the page sheet: desktop layout and ad blocking.
    private func applySiteSettings(_ url: URL?) {
        guard let webView = existingWebView, let url, ["http", "https"].contains(url.scheme?.lowercased()) else { return }
        let site = SiteSettings.shared.entry(for: url, isPrivate: isPrivate)
        // WebKit appends the app name to its Mac string too, and a Mobile token there undid the desktop layout.
        webView.customUserAgent = site.desktop ? Self.desktopUserAgent : nil
        ContentBlocker.shared.setBlocking(site.blockAds, for: webView)
    }

    /// A window opened for a download or another app never gets a page: left alone it stayed blank and "loading".
    private func closeUnusedWindow() {
        guard openerID != nil, pageURL == nil else { return }
        // After WebKit has its answer.
        Task {
            guard pageURL == nil, let model, model.tabs.contains(where: { $0 === self }) else { return }
            model.closeFromPage(self)
        }
    }

    /// WebKit's undocumented "allow without trying app links": left to itself it opens a tapped web link's app unasked.
    private static let allowInFir = WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow

    /// Opens a tapped web link in its site's app as the user answered for that site, or asks. False loads it in Fir.
    private func handToApp(_ action: WKNavigationAction) async -> Bool {
        guard let url = action.request.url, let site = AppLinks.site(url), action.request.httpMethod == "GET",
              [.linkActivated, .other].contains(action.navigationType) else { return false }
        // Optional for the same reason as above.
        let source: WKFrameInfo? = action.sourceFrame
        guard !openedBySubframe, source?.isMainFrame != false else { return false }
        // Once per tap: what follows it is its redirect.
        if lastTap != linkTap, Date.now.timeIntervalSince(lastTap) < 1 {
            linkTap = lastTap
            linkSite = pageURL.flatMap(AppLinks.site)
        }
        // A link may never commit, and a script must not use its tap much later.
        guard let from = linkSite, from != site, Date.now.timeIntervalSince(linkTap) < 5 else { return false }
        let links = AppLinks.shared
        let saved = links.siteAnswers[site]
        switch AppLinks.decideWeb(site, saved: saved, hasApp: links.hasApp(site), isPrivate: isPrivate, mayOpenUnasked: mayOpenAppUnasked) {
        case .refuse:
            // Never Open covers what the link redirects to.
            if saved == .never { linkSite = nil }
            return false
        case .open:
            guard showsDialogs, !LockWindow.isShown, UIApplication.shared.applicationState == .active else { return false }
            // Before iOS answers, or a second link of the same tap opened its app too.
            mayOpenAppUnasked = false
            guard await links.openWeb(url) else {
                mayOpenAppUnasked = true
                return false
            }
            linkSite = nil
            if action.targetFrame != nil { stopUpgrade() }
            links.note(site, hasApp: true)
            return true
        case .ask(let choices):
            guard !asksToOpenApp, mayShowDialog() else { return false }
            asksToOpenApp = true
            defer { asksToOpenApp = false }
            mayOpenAppUnasked = false
            linkSite = nil
            // Its site answered; left running, the upgrade's timeout would warn over the question.
            if action.targetFrame != nil { stopUpgrade() }
            guard let picked = await PageDialog.choose(String(localized: "Open \"\(AppLinks.siteLabel(site))\" links in another app?"),
                                                       host: pageURL?.host() ?? from, options: choices.map(Self.title),
                                                       cancel: String(localized: "Open in Fir")) else { return false }
            if choices[picked] == .never {
                links.save(.never, forSite: site)
                return false
            }
            let opened = await links.openWeb(url)
            // The app may be gone since.
            if !isPrivate { links.note(site, hasApp: opened) }
            if opened, choices[picked] == .always { links.save(.always, forSite: site) }
            return opened
        }
    }

    private static func title(_ choice: AppLinks.Choice) -> String {
        switch choice {
        case .once: String(localized: "Open Once")
        case .always: String(localized: "Always Open")
        case .never: String(localized: "Never Open")
        }
    }

    /// Opens another app's link as the user answered for its scheme, or asks.
    private func openApp(_ url: URL, scheme: String, host: String, tapped: Bool, justTapped: Bool) async {
        let links = AppLinks.shared
        switch AppLinks.decide(scheme, saved: links.answers[scheme], isPrivate: isPrivate, tapped: tapped,
                               mayOpenUnasked: mayOpenAppUnasked) {
        case .refuse:
            // Only after a tap: a script could keep the capsule on screen.
            guard justTapped, showsDialogs else { return }
            lastTap = .distantPast
            ActionFeedback.show(.appLinkBlocked)
        case .open:
            // Under the lock Fir is active too, and a question would wait there unseen.
            guard showsDialogs, !LockWindow.isShown, UIApplication.shared.applicationState == .active else { return }
            mayOpenAppUnasked = false
            await UIApplication.shared.open(url)
        case .ask(let choices):
            guard !asksToOpenApp, mayShowDialog() else { return }
            asksToOpenApp = true
            defer { asksToOpenApp = false }
            // The answer covers this link only; the page's next one waits for a tap.
            mayOpenAppUnasked = false
            guard choices.count > 1 else {
                guard await PageDialog.present(String(localized: "Open this page in another app?"), host: host,
                                               cancel: String(localized: "Cancel"), confirm: String(localized: "Open")) != nil else { return }
                await UIApplication.shared.open(url)
                return
            }
            guard let picked = await PageDialog.choose(String(localized: "Open \"\(AppLinks.label(scheme))\" links in another app?"),
                                                       host: host, options: choices.map(Self.title)) else { return }
            if choices[picked] == .never { return links.save(.never, for: scheme) }
            // Kept only once an app took it: a link no app here opens says nothing about one installed later.
            if await UIApplication.shared.open(url), choices[picked] == .always { links.save(.always, for: scheme) }
        }
    }

    /// Another load took the upgraded one's place: its failure or silence says nothing about the upgraded site.
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if let upgradeNavigation, navigation !== upgradeNavigation { stopUpgrade() }
    }

    /// Redirected after sending, as most sign-ins are: the form is not in the list.
    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        if formTurnsPlain { sendsForm = false }
        // The upgraded site answered and named another one: what comes of that isn't its own. Its www. address is.
        if let upgradedFrom, navigation != nil, navigation === upgradeNavigation,
           webView.url?.registrableDomain != upgradedFrom.registrableDomain {
            leaveUpgradedSite()
        }
    }

    /// With another load already asked for, `webView.url` names that one, not the page that arrived: a site could
    /// show itself under any address. The list's item is right then; a page with no address leaves it unchanged.
    static func committedURL(_ url: URL?, item: URL?) -> URL? {
        guard let item, let scheme = url?.scheme?.lowercased(), ["http", "https"].contains(scheme) else { return url }
        return item
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        pageURL = Self.committedURL(webView.url, item: webView.backForwardList.currentItem?.url)
        // Save Image belongs to the pressed link's page, not to pages the glance moved on to.
        if webView.backForwardList.backItem != nil { linkImage = nil }
        stopUpgrade()
        loadFailure = nil
        if sendsForm || !remembersHistory { historyStaysOffDisk = true }
        sendsForm = false
        formTurnsPlain = false
        linkSite = nil
        // A tap belongs to the page it was on.
        linkTap = lastTap
        lastCommit = .now
        if reloadsOnCommit {
            reloadsOnCommit = false
            webView.reload()
        }
        dialogsThisPage = 0
        needsReload = false
        openedBySubframe = false
        isTranslated = false
        isReaderable = false
        readerRequest = nil
        applyPageZoom(changed: false)
        PasswordAutofill.shared.pageChanged(in: webView)
        ExtensionManager.shared.tabChanged(self, .URL)
    }

    /// Files the page can't show, or sends as attachments, are downloaded instead.
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        let disposition = (navigationResponse.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        let isAttachment = disposition?.lowercased().hasPrefix("attachment") == true
        if navigationResponse.canShowMIMEType, !isAttachment { return .allow }
        stopUpgrade()
        guard navigationResponse.isForMainFrame else { return .cancel }
        linkSite = nil
        // The page stays, and its own settings with it.
        applySiteSettings(pageURL)
        guard await askToDownload(navigationResponse.response.suggestedFilename, from: navigationResponse.response.url) else {
            closeUnusedWindow()
            return .cancel
        }
        return .download
    }

    /// `source` names the question in a window with no page yet.
    private func askToDownload(_ name: String?, from source: URL?) async -> Bool {
        guard mayShowDialog() else { return false }
        return await PageDialog.present(name.map { String(localized: "Do you want to download \"\($0)\"?") }
                                            ?? String(localized: "Do you want to download this file?"),
                                        host: (pageURL ?? source)?.displayHost ?? "", cancel: String(localized: "Cancel"),
                                        confirm: String(localized: "Download")) != nil
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        DownloadManager.shared.track(download)
        if navigationAction.targetFrame?.isMainFrame == true { closeUnusedWindow() }
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        DownloadManager.shared.track(download)
        closeUnusedWindow()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Again once loaded, in case the page rewrote its viewport tag.
        applyPageZoom(changed: false)
        Task { await checkReaderable() }
        if SiteSettings.shared.entry(for: webView.url, isPrivate: isPrivate).reader { readerRequest = webView.url }
        // Finishing comes just before the first paint.
        if !hasPainted {
            Task {
                try? await Task.sleep(for: .milliseconds(150))
                if loadedWebView === webView { hasPainted = true }
            }
        }
        webView.scrollView.refreshControl?.endRefreshing()
        // Keeps the card current even for tabs never sent back to the deck before quitting. Finishing
        // the load comes before the first paint, so give it a moment or the snapshot is blank.
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            refreshSnapshot()
        }
        // A sheet page already dropped counts no visit.
        if !isPrivate, model?.livePages.contains(where: { $0 === self }) == true {
            Task { await adoptPageIcons() }
            recordVisit()
        }
    }

    func recordVisit() {
        // The committed address: webView.url can already be the next page, still loading.
        guard !isPrivate, let url = pageURL, UserDefaults.standard.bool(forKey: SettingsKey.rememberHistory, default: true) else { return }
        let title = loadedWebView?.title
        Task.detached(priority: .utility) { HistoryStore.shared?.recordVisit(url, title: title) }
    }

    private func adoptPageIcons() async {
        let script = "Array.from(document.querySelectorAll('link[rel*=icon]')).map(l => [l.rel, l.href, l.getAttribute('sizes') || ''])"
        guard let host = pageURL?.host(),
              let rows = try? await webView.evaluateJavaScript(script) as? [[String]] else { return }
        let links = rows.filter { $0.count == 3 }.map { (rel: $0[0], href: $0[1], sizes: $0[2].isEmpty ? nil : $0[2]) }
        await Favicons.shared.adopt(links, host: host)
    }

    /// Like Safari, reload when the content process dies; a second crash within 10 s is left alone.
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        webView.scrollView.refreshControl?.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        webView.scrollView.refreshControl?.endRefreshing()
        let failure = error as NSError
        // The page on screen keeps its own settings, not those of the site that didn't come. A moment later: a load
        // that replaced the failed one brings its own, and WebKit reports its start only after this.
        Task {
            try? await Task.sleep(for: .milliseconds(100))
            if !webView.isLoading { applySiteSettings(pageURL) }
        }
        // A filter list blocked the page (104): no reason to offer the site over plain HTTP, as an upgrade timeout would.
        if failure.domain == "WebKitErrorDomain", failure.code == 104 {
            stopUpgrade()
            loadFailure = LoadFailure(url: failure.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? url,
                                      message: String(localized: "A filter list blocked this page."))
            return
        }
        // Not a replaced or cancelled load: those say nothing about the site, but end an upgrade, whose timeout
        // would otherwise offer plain HTTP.
        guard failure.domain == NSURLErrorDomain, failure.code != NSURLErrorCancelled else {
            // Nor the load that redirected to the address now being upgraded: ending that one started it all over.
            if navigation != nil, navigation === upgradeNavigation {
                // Its own upgrade cut short on the way back to http: the site has no https to give.
                let downgraded = failure.domain == "WebKitErrorDomain" && failure.code == 102 && askedPlainAgain ? upgradedFrom : nil
                stopUpgrade()
                if let downgraded { Task { await offerInsecure(downgraded) } }
            }
            return
        }
        let plain = navigation === upgradeNavigation ? upgradedFrom : nil
        stopUpgrade()
        if let plain, HTTPSOnly.isSecureFailure(error) {
            Task { await offerInsecure(plain, remember: !HTTPSOnly.isCertificateFailure(error)) }
        } else {
            loadFailure = LoadFailure(url: failure.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? url, message: failure.localizedDescription)
        }
    }

    /// HTTPS-Only couldn't reach the site securely: asks before opening it over plain HTTP.
    private func offerInsecure(_ url: URL, remember: Bool = true) async {
        // The timeout runs this itself: ending the upgrade later must not cancel the question.
        upgradeTimeout = nil
        stopUpgrade()
        // A covered or dropped page may not ask: Continue would allow a site the user is not looking at.
        guard let host = url.host(), mayShowDialog(), await PageDialog.present(
            String(localized: "This site doesn't support a secure connection. Anything you send could be seen by others on the network."),
            host: host, cancel: String(localized: "Cancel"), confirm: String(localized: "Continue")) != nil else {
            loadFailure = LoadFailure(url: url, message: String(localized: "This site doesn't support a secure connection."))
            return
        }
        HTTPSOnly.allow(host, permanently: remember && !isPrivate)
        webView.load(URLRequest(url: url))
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        hasPainted = false
        // iOS reclaims hidden tabs together; reloading them all at once only brings on more of it.
        if webView.isHidden || webView.window == nil {
            needsReload = true
            return
        }
        if let lastCrash, Date.now.timeIntervalSince(lastCrash) < 10 {
            loadFailure = LoadFailure(url: url, message: String(localized: "This page keeps crashing."))
            return
        }
        lastCrash = .now
        mayOpenAppUnasked = false
        webView.reload()
    }
}

@MainActor
@Observable
final class BrowserModel {
    private(set) var tabs: [BrowserTab] {
        didSet {
            for tab in tabs { tab.model = self }
            ExtensionManager.shared.tabsChanged(from: oldValue, to: tabs)
        }
    }
    var selectedID: BrowserTab.ID? {
        // Leaving a tab is its last view, as is arriving at one.
        didSet {
            guard oldValue != selectedID else { return }
            // Made here, not by the page view's update: its first observation writes observed state.
            _ = selected.webView
            for tab in tabs where tab.id == oldValue || tab.id == selectedID { tab.lastViewed = .now }
            // Every tab out of sight, not only the one just left: a popup hop would skip its opener. A page's own
            // popup leaves its call running.
            stopMediaCapture(of: tabs.filter { $0.id != selectedID && $0.id != selected.openerID })
            let previous = tabs.first { $0.id == oldValue }
            ExtensionManager.shared.tabActivated(selected, previous: previous)
            // Here, not in `select`: slides, closes and the overview change the tab without it.
            if previous?.isPrivate == true, !selected.isPrivate { lockPrivate() }
        }
    }
    /// The workspace the deck shows and new tabs go into; nil for this iPhone's own tabs.
    var space: String? {
        // Leaving Private locks it, as in Yab: coming back asks for Face ID. Not while a private page is
        // still in front: a regular new tab from it moves here first, and the lock closed its search.
        didSet {
            if oldValue == Self.privateSpace, space != Self.privateSpace, !selected.isPrivate { lockPrivate() }
        }
    }
    static let privateSpace = "private"

    /// Something private can be on screen: a private tab, or the overview or a search sheet showing Private.
    static func showsPrivate(selected: BrowserTab, space: String?) -> Bool {
        selected.isPrivate || space == privateSpace
    }
    /// Private tabs are hidden behind Face ID until unlocked.
    private(set) var privateLocked = false
    @ObservationIgnored private var unlockingPrivate = false
    /// Shared by all private tabs, like Safari; dropped with the last one so the next starts clean.
    @ObservationIgnored private var privateStore: WKWebsiteDataStore?
    /// Set from outside the view tree (the widget's link, a quick action, a control); the root view
    /// opens a new tab or its search and clears it.
    var searchRequested: SearchRequest?
    /// A search is open over the page: the page's keyboard shortcuts keep still.
    @ObservationIgnored var isSearching = false
    /// Set with the search that should listen; the search takes it.
    var voiceRequested = false
    /// Set as the search sheet leaves; its question's sheet can only rise once that one has gone.
    var intelligenceRequest: IntelligenceSearchRequest?
    /// Raised to draw a zoomed sheet's source anew: UIKit hides the view the sheet grew out of until the
    /// sheet's transition ends, about a second after it looks done.
    var sheetSourceCopy = 0
    /// Where the bar draws the page's host, so the search field closing onto the bar lands its text there.
    /// Not observed: it moves with every swipe.
    @ObservationIgnored var barHostFrame: CGRect?
    /// The bar's address capsule, so the field lands on its edges: back and forward narrow it.
    @ObservationIgnored var barCapsuleFrame: CGRect?
    /// Pages in the link sheet, each over the last: glances from link previews, or one link from another app.
    /// Their tabs are not in `tabs` until opened as one.
    private(set) var sheetPages: [SheetPage] = [] {
        didSet { ExtensionManager.shared.sheetTabsChanged(to: sheetPages.map(\.tab)) }
    }
    /// A held link on iPhone: the link sheet itself peeks up until the long press grows it or the finger lets go.
    var linkPeek = LinkPeek.none
    enum LinkPeek { case none, rising, opening }
    static let linkPeekRise = Duration.milliseconds(600)
    /// How long a link is held before the sheet comes: Safari's preview comes at about this time.
    static let linkHold = Duration.milliseconds(400)
    static let lateLinkPeekRise = Duration.milliseconds(300)
    var linkPeekRisen = ContinuousClock.Instant.now
    struct SheetPage: Identifiable {
        let tab: BrowserTab
        /// The tab a glance came from; nil for a link from another app.
        let source: BrowserTab?
        var target: SheetTarget
        /// The target it started with, offered in the menu even when it is no Zen workspace.
        let home: SheetTarget
        /// Opened in the sheet that peeked for its hold: the page starts at the peek and the sheet rises from there.
        var fromPeek = false
        var id: BrowserTab.ID { tab.id }
    }
    /// Where Open puts a sheet page: back in the tab it came from, or as a new tab of a workspace.
    enum SheetTarget: Hashable {
        case thisTab
        case space(String?)
        var space: String? { if case .space(let space) = self { space } else { nil } }
    }
    /// Every page that holds a live web view: tabs and sheet pages.
    var livePages: [BrowserTab] { tabs + sheetPages.map(\.tab) }
    func isSheetPage(_ tab: BrowserTab) -> Bool { sheetPages.contains { $0.tab === tab } }
    /// `address` edits the current tab's address, as Command-L does in Safari; `newTab` follows the New Tab style.
    enum SearchRequest { case tab, privateTab, address, newTab, voice }
    /// Counts links opened from other apps; the root view closes search on each so the page shows.
    private(set) var linksOpened = 0
    /// An open tab picked on a start page or in search; the root view slides the page over to it and clears this.
    var tabSwitch: TabSwitch?
    struct TabSwitch {
        let tab: BrowserTab
        /// The blank tab it was picked on, dropped once the page shows the other.
        let blank: BrowserTab?
        /// The tile it was picked by, for the page to grow out of.
        let from: CGRect?
    }

    /// A tab closed on this iPhone, newest first; private tabs leave none.
    struct ClosedTab: Codable, Identifiable {
        var id = UUID()
        let url: URL
        let title: String
        let spaceID: String?
        /// The essential or pinned tab it was opened from, which it stands for again when reopened.
        var tile: String? = nil
        /// Nil for tabs closed before Fir kept it.
        var closedAt: Date? = nil
    }

    private(set) var recentlyClosed = storedRecentlyClosed

    private static var storedRecentlyClosed: [ClosedTab] {
        guard let data = UserDefaults.standard.data(forKey: closedKey) else { return [] }
        return (try? JSONDecoder().decode([ClosedTab].self, from: data)) ?? []
    }

    private static let closedKey = "recentlyClosedTabs"

    init() {
        let session: SessionStore.Session?
        do { session = try SessionStore.load() } catch { session = nil; restorePending = true }
        do { archived = try ArchiveStore.load() } catch { archivePending = true }
        tabs = session?.tabs.map(BrowserTab.init(restoring:)) ?? []
        localFolders = session?.localFolders ?? []
        localPins = session?.localPins ?? []
        if tabs.isEmpty { tabs = [BrowserTab()] }
        selectedID = tabs.contains { $0.id == session?.selectedID } ? session?.selectedID : tabs.last?.id
        space = selected.spaceID
        searchRequested = UserDefaults.standard.bool(forKey: SettingsKey.keyboardAtLaunch) ? .tab : nil
        // didSet doesn't run in an initializer.
        for tab in tabs { tab.model = self }
        // Saving a login asks like any page dialog: only for the page in front, a few times per page.
        PasswordAutofill.shared.mayAskToSave = { [weak self] webView in
            self?.livePages.first { $0.existingWebView === webView }?.mayShowDialog() ?? false
        }
        adoptLegacyPins()
        // Tabs left unviewed while Fir was closed go at launch, not only on the next return to it.
        sweepIdleTabs()
        _ = selected.webView
    }

    /// A launch while the phone was locked couldn't read the saved files. Saving waits, or it would overwrite
    /// them with a blank session; they load at the first unlock.
    @ObservationIgnored private(set) var restorePending = false
    @ObservationIgnored private var archivePending = false

    func restoreIfPending() {
        // Unreadable while unlocked means damaged, not locked: waiting on it would stop saving for good.
        let unlocked = UIApplication.shared.isProtectedDataAvailable
        if archivePending {
            if let saved = try? ArchiveStore.load() {
                archivePending = false
                archived = saved + archived
            } else if unlocked {
                archivePending = false
            }
        }
        guard restorePending else { return }
        let loaded: SessionStore.Session?
        do { loaded = try SessionStore.load() } catch {
            if unlocked { restorePending = false }
            return
        }
        restorePending = false
        // As unreadable as the session was; saved empty, the next closed tab would overwrite the list.
        if recentlyClosed.isEmpty { recentlyClosed = Self.storedRecentlyClosed }
        guard let session = loaded else { return }
        localFolders = session.localFolders ?? []
        localPins = session.localPins ?? []
        let restored = session.tabs.map(BrowserTab.init(restoring:))
        guard !restored.isEmpty else { return }
        // A link opened from another app before the unlock stays; the blank launch tab goes.
        let blanks = tabs.filter { $0.url == nil }
        let opened = tabs.filter { $0.url != nil }
        tabs = restored + opened
        selectedID = opened.last?.id ?? (tabs.contains { $0.id == session.selectedID } ? session.selectedID : tabs.last?.id)
        space = selected.spaceID
        for tab in blanks { discard(tab) }
        adoptLegacyPins()
        adoptLocalTabs()
    }

    /// Pinned before pins outlived their tabs.
    private func adoptLegacyPins() {
        for tab in tabs where tab.isPinned && tab.spaceID == nil && tab.localPinID == nil {
            if let url = tab.url { tab.localPinID = localPin(for: url, title: tab.title) }
        }
    }

    /// Writes off the main thread: on it, the file write cost a frame of the deck transition.
    func save() {
        guard !restorePending else { return }
        // Reopened, restored by Undo or archived before the default was set: none may stay in the hidden section.
        moveLocalTabs()
        pruneLocalFolders()
        let session = SessionStore.Session(
            tabs: tabs.filter { !$0.isPrivate }.map {
                SessionStore.Tab(id: $0.id, url: $0.url, title: $0.url == nil ? "" : $0.title, spaceID: $0.spaceID,
                                 // The one in front is still being viewed.
                                 lastViewed: $0.id == selectedID ? .now : $0.lastViewed,
                                 pinned: $0.isPinned, zenPinID: $0.zenPinID,
                                 zenEssentialID: $0.zenEssentialID, zenFolder: $0.fromZenFolder ? true : nil,
                                 localFolder: $0.localFolderID, localPin: $0.localPinID, tile: $0.tileID, history: $0.savedHistory)
            },
            selectedID: selectedID,
            localFolders: localFolders,
            localPins: localPins
        )
        Self.saveQueue.async { SessionStore.save(session) }
    }

    /// Pages cleared from History must not come back under a tab's Back. A list has no dates, so every tab used
    /// since `start` loses its whole list; nil means all tabs.
    func forgetTabHistory(since start: Date?) {
        AppLinks.shared.forgetAppSites()
        for tab in livePages + [undo?.tab].compactMap(\.self) {
            if let start, tab.id != selectedID, max(tab.lastViewed, tab.lastCommit) < start { continue }
            tab.forgetHistory()
        }
        // One with no date may be as new as any.
        recentlyClosed.removeAll { closed in start.map { closed.closedAt ?? .distantFuture >= $0 } ?? true }
        storeRecentlyClosed()
        save()
    }

    /// Pages deleted from History: one row can stand for several addresses.
    func forgetTabHistory(of urls: [URL]) {
        for tab in livePages + [undo?.tab].compactMap(\.self) where urls.contains(where: tab.historyHolds) { tab.forgetHistory() }
        for site in Set(urls.compactMap(AppLinks.site)) { AppLinks.shared.note(site, hasApp: false) }
        recentlyClosed.removeAll { urls.contains($0.url) }
        storeRecentlyClosed()
        save()
    }

    /// Serial, so an older session never overwrites a newer one.
    private static let saveQueue = DispatchQueue(label: "Fir.session", qos: .utility)

    var selected: BrowserTab {
        tabs.first { $0.id == selectedID } ?? tabs[0]
    }

    /// The tabs of the deck's workspace, in deck order.
    var spaceTabs: [BrowserTab] { tabs(in: space) }

    func tabs(in space: String?) -> [BrowserTab] {
        let (placed, rest) = foldersFirst(in: space)
        return placed + rest
    }

    /// The tab overview's order. Recently Used keeps folders leading and puts the rest oldest first, so the
    /// tab in use is last, on the right, as cards slide in over the ones before them.
    func overviewTabs(in space: String?) -> [BrowserTab] {
        let (placed, rest) = foldersFirst(in: space)
        guard UserDefaults.standard.string(forKey: SettingsKey.tabOrder) == TabOrder.recent.rawValue else { return placed + rest }
        // Tabs opened since the last settle are the newest: last, as in Opened order.
        return placed + rest.enumerated()
            .sorted { (recentRanks[$0.1.id] ?? .max, $0.0) < (recentRanks[$1.1.id] ?? .max, $1.0) }.map(\.1)
    }

    var overviewTabs: [BrowserTab] { overviewTabs(in: space) }

    /// Recently Used ranks, taken only while the page covers the overview: a tap on a card reshuffled the grid under the growing page.
    private var recentRanks: [BrowserTab.ID: Int] = [:]

    func settleOverviewOrder() {
        // The open tab is the one in use now; the tab it replaced was stamped as it was left.
        let ranks = Dictionary(uniqueKeysWithValues: tabs
            .sorted { ($0.id == selectedID ? .distantFuture : $0.lastViewed) < ($1.id == selectedID ? .distantFuture : $1.lastViewed) }
            .enumerated().map { ($1.id, $0) })
        if ranks != recentRanks { recentRanks = ranks }
    }

    private func foldersFirst(in space: String?) -> (placed: [BrowserTab], rest: [BrowserTab]) {
        let all = tabs.filter { $0.spaceID == space }
        // Folders lead, in Zen's order (as at the top of Zen's sidebar) or the order they were made in.
        let place: (BrowserTab) -> Int?
        if let space {
            guard let folders = zenFolders[space] else { return ([], all) }
            let rank = Dictionary(folders.flatMap(\.tabs).enumerated().map { ($1.id, $0) }) { first, _ in first }
            place = { $0.fromZenFolder ? $0.zenPinID.flatMap { rank[$0] } : nil }
        } else {
            guard !localFolders.isEmpty else { return ([], all) }
            let rank = Dictionary(uniqueKeysWithValues: localFolders.enumerated().map { ($1.id, $0) })
            place = { $0.localFolderID.flatMap { rank[$0] } }
        }
        // Stable: within a folder, tabs keep the order they joined in.
        let placed = all.enumerated().compactMap { offset, tab in place(tab).map { ($0, offset, tab) } }
            .sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
        return (placed, all.filter { place($0) == nil })
    }

    /// Zen's folders per workspace, as last synced.
    private(set) var zenFolders: [String: [ZenWorkspaces.Folder]] = [:]

    /// Zen's essentials and loose pins as last synced; nil before any Zen data, when every tie still counts.
    @ObservationIgnored var zenTileIDs: Set<String>?

    /// Every record Zen has. A pin or essential gone from it, on the computer or from its tile, takes its tab's mark
    /// along; one never seen here may still be on its way, as after a launch from saved data.
    @ObservationIgnored var zenRecordIDs: Set<String> = [] {
        didSet {
            let gone = oldValue.subtracting(zenRecordIDs)
            guard !gone.isEmpty else { return }
            for tab in tabs where !tab.fromZenFolder {
                if let id = tab.zenPinID, gone.contains(id) { (tab.zenPinID, tab.isPinned) = (nil, false) }
                if let id = tab.zenEssentialID, gone.contains(id) { tab.zenEssentialID = nil }
            }
            save()
        }
    }

    /// The workspaces Zen last reported; empty before any Zen data. Observed, as the switcher and Settings follow
    /// whether the default workspace is in effect.
    var zenSpaceIDs: Set<String> = [] {
        didSet { if zenSpaceIDs != oldValue { adoptLocalTabs() } }
    }

    /// The Zen workspace chosen to stand for this iPhone's own tabs. Kept while Zen doesn't list it, so a sync
    /// that drops out and comes back doesn't lose it.
    var defaultWorkspace = UserDefaults.standard.string(forKey: SettingsKey.defaultWorkspace) {
        didSet {
            UserDefaults.standard.set(defaultWorkspace, forKey: SettingsKey.defaultWorkspace)
            adoptLocalTabs()
        }
    }

    /// The default workspace while Zen lists it: where tabs with no workspace of their own go. Nil means this
    /// iPhone's own tabs.
    var defaultSpace: String? {
        defaultWorkspace.flatMap { zenSpaceIDs.contains($0) ? $0 : nil }
    }

    private func adoptLocalTabs() {
        if moveLocalTabs() { save() }
    }

    /// This iPhone's own tabs become ordinary cards of the default workspace; their local folders and pin ties
    /// go, the pins list stays for when the default is cleared. True if any moved.
    @discardableResult private func moveLocalTabs() -> Bool {
        guard let home = defaultSpace else { return false }
        if space == nil { space = home }
        let local = tabs.filter { $0.spaceID == nil }
        for tab in local {
            tab.move(to: home)
            tab.localFolderID = nil
            tab.localPinID = nil
            tab.isPinned = false
        }
        return !local.isEmpty
    }

    /// Folders of this iPhone's own tabs; Zen never sees them until one is moved into a workspace.
    private(set) var localFolders: [LocalFolder] = []

    /// The folder a tab is in, in Zen or on this iPhone.
    func folder(of tab: BrowserTab) -> DeckFolder? {
        if let local = tab.localFolderID, let folder = localFolders.first(where: { $0.id == local }) {
            return DeckFolder(id: folder.id.uuidString, name: folder.name, local: folder.id)
        }
        return zenFolder(of: tab).map { DeckFolder(id: $0.id, name: $0.name, local: nil) }
    }

    /// The Zen folder a tab stands in for, if any.
    private func zenFolder(of tab: BrowserTab) -> ZenWorkspaces.Folder? {
        guard tab.fromZenFolder, let id = tab.zenPinID, let space = tab.spaceID else { return nil }
        return zenFolders[space]?.first { $0.tabs.contains { $0.id == id } }
    }

    /// A new folder of this iPhone's tabs, holding `tab`.
    func createLocalFolder(named name: String, with tab: BrowserTab) {
        let folder = LocalFolder(name: name)
        localFolders.append(folder)
        tab.localFolderID = folder.id
        save()
    }

    func addToLocalFolder(_ tab: BrowserTab, _ folder: LocalFolder.ID) {
        tab.localFolderID = folder
        save()
    }

    /// Out of its folder; a folder left empty goes too.
    func removeFromLocalFolder(_ tab: BrowserTab) {
        tab.localFolderID = nil
        save()
    }

    /// The folder goes, its tabs stay as ordinary tabs.
    func ungroup(_ folder: LocalFolder.ID) {
        for tab in tabs where tab.localFolderID == folder { tab.localFolderID = nil }
        localFolders.removeAll { $0.id == folder }
        save()
    }

    /// Takes the folder off this iPhone's list as its tabs move into Zen; `restore` puts it back.
    func detachLocalFolder(_ folder: LocalFolder.ID) -> (LocalFolder, index: Int)? {
        guard let index = localFolders.firstIndex(where: { $0.id == folder }) else { return nil }
        return (localFolders.remove(at: index), index)
    }

    func restoreLocalFolder(_ folder: LocalFolder, at index: Int) {
        localFolders.insert(folder, at: min(index, localFolders.count))
        save()
    }

    /// Folders with no tab left go, and a tab whose folder went (say, closed then undone) leaves it.
    private func pruneLocalFolders() {
        let used = Set(tabs.compactMap(\.localFolderID))
        localFolders.removeAll { !used.contains($0.id) }
        let kept = Set(localFolders.map(\.id))
        for tab in tabs where tab.localFolderID.map({ !kept.contains($0) }) == true { tab.localFolderID = nil }
    }

    /// Keeps one tab per Zen folder tab, in the folder's workspace: adds the new, drops those Zen no longer
    /// has. One that was opened stays, as an ordinary tab, rather than take a page away. Nil (signed out,
    /// workspaces off) drops them all.
    func mirror(_ zen: ZenWorkspaces?) {
        let folders = zen?.foldersBySpace ?? [:]
        var wanted: [String: (tab: ZenWorkspaces.Tab, url: URL, space: String)] = [:]
        for (space, list) in folders {
            for zenTab in list.flatMap(\.tabs) {
                if let url = zenTab.url { wanted[zenTab.id] = (zenTab, url, space) }
            }
        }
        var changed = false
        for tab in tabs where tab.fromZenFolder {
            let entry = tab.zenPinID.flatMap { wanted[$0] }
            let kept = tab.wasOpened || tab.id == selectedID
            if let entry, entry.space == tab.spaceID {
                // Changed in Zen since: a card nobody opened here shows and opens what Zen has now.
                guard !kept, tab.url != entry.url || (!entry.tab.title.isEmpty && tab.title != entry.tab.title),
                      let position = tabs.firstIndex(where: { $0 === tab }) else { continue }
                tabs[position] = BrowserTab(zenFolderTab: entry.tab, url: entry.url, spaceID: entry.space, id: tab.id)
            } else if let entry, kept {
                // Its folder moved to another workspace: the tab follows, or it would lose its page to a second card.
                tab.move(to: entry.space)
                if tab.id == selectedID { space = entry.space }
            } else if kept {
                tab.leaveZenFolder(stillPinned: tab.zenPinID.map { zen?.tileIDs.contains($0) == true } ?? false)
            } else {
                discard(tab)
            }
            changed = true
        }
        let have = Set(tabs.filter(\.fromZenFolder).compactMap(\.zenPinID))
        for (id, entry) in wanted.sorted(by: { $0.key < $1.key }) where !have.contains(id) {
            tabs.append(BrowserTab(zenFolderTab: entry.tab, url: entry.url, spaceID: entry.space))
            changed = true
        }
        zenFolders = folders
        if changed { save() }
    }

    /// Back in its Zen folder as the record it still is there, in place of the unopened card `mirror` put in for it.
    /// False when that card has been opened since: both stay.
    func rejoinZenFolder(_ tab: BrowserTab, as id: String) -> Bool {
        if let standIn = tabs.first(where: { $0 !== tab && $0.fromZenFolder && $0.zenPinID == id }) {
            guard !standIn.wasOpened, standIn.id != selectedID else { return false }
            discard(standIn)
        }
        tab.joinZenFolder(as: id)
        save()
        return true
    }

    /// Closing a folder's tab unloads it, as in Zen: a fresh unloaded one takes its place. Closed from its
    /// page the neighbour comes to the front; in the deck the card stays, so the deck doesn't move.
    private func unload(_ tab: BrowserTab, to zenTab: ZenWorkspaces.Tab, url: URL, inPlace: Bool, announced: Bool = true) {
        guard let space = tab.spaceID, let position = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        let siblings = neighbours(in: space, inPlace: inPlace).filter { $0.id == tab.id || !$0.isStandIn }
        let index = siblings.firstIndex { $0.id == tab.id } ?? 0
        let fresh = BrowserTab(zenFolderTab: zenTab, url: url, spaceID: space, id: tab.id)
        tabs[position] = fresh
        detach(tab)
        if selectedID == tab.id {
            let others = siblings.filter { $0.id != tab.id }
            // Closed from its page with nothing opened to go to: a new tab, not a folder's page nobody asked for.
            selectedID = inPlace ? fresh.id
                : others.isEmpty ? appendBlank(in: space).id : others[min(index, others.count - 1)].id
        }
        SessionStore.deleteSnapshot(for: tab.id)
        save()
        if announced { unloaded = Unloaded(folder: zenFolder(of: fresh)?.name) }
    }

    /// Says a folder's tab was unloaded, not closed: its card stays in the folder, so "closed" would mislead.
    struct Unloaded: Equatable {
        var id = UUID()
        let folder: String?
    }

    var unloaded: Unloaded?

    /// A pinned tab is never archived. It keeps its place in the deck like any other tab: held at the front,
    /// a page left from it shrank onto a card the next one covered.
    func setPinned(_ pinned: Bool, _ tab: BrowserTab) {
        guard tab.isPinned != pinned else { return }
        tab.isPinned = pinned
        if pinned, tab.spaceID == nil, let url = tab.url {
            tab.localPinID = localPin(for: url, title: tab.title)
        } else if !pinned, let id = tab.localPinID {
            unpin(id)
        }
        save()
    }

    /// This iPhone's pins, listed on the start page. Closing a tab leaves its pin.
    private(set) var localPins: [LocalPin] = []

    private func localPin(for url: URL, title: String) -> LocalPin.ID {
        if let pin = localPins.first(where: { $0.url == url }) { return pin.id }
        let pin = LocalPin(url: url, title: title)
        localPins.append(pin)
        return pin.id
    }

    func unpin(_ id: LocalPin.ID) {
        localPins.removeAll { $0.id == id }
        for tab in tabs where tab.localPinID == id {
            tab.localPinID = nil
            tab.isPinned = false
        }
        save()
    }

    /// Back to its tab if one is open, else in a new one that stands for the pin. A blank tab it was
    /// opened from goes, since the pin has a tab of its own.
    func open(_ pin: LocalPin, replacing blank: BrowserTab? = nil) {
        if let tab = tabs.first(where: { $0.localPinID == pin.id }) {
            select(tab)
        } else {
            let tab = BrowserTab(url: pin.url, dataStore: dataStore(for: nil))
            tab.isPinned = true
            tab.localPinID = pin.id
            tabs.append(tab)
            select(tab)
        }
        if let blank, blank.url == nil, blank.localPinID == nil { discard(blank) }
        save()
    }

    /// The tab that stands for a Zen essential or pinned tab: opened from its tile, or added to Zen from here.
    /// Never a private tab, nor a Zen folder's, which has its own card.
    func tab(forTile id: String) -> BrowserTab? {
        tabs.first { !$0.isPrivate && ($0.tileID == id || $0.zenEssentialID == id || !$0.fromZenFolder && $0.zenPinID == id) }
    }

    /// Back to the tile's tab, wherever it is; false when none is open. A blank tab it was opened from goes.
    func selectTile(_ id: String, replacing blank: BrowserTab? = nil) -> Bool {
        guard let tab = tab(forTile: id) else { return false }
        select(tab)
        if let blank, blank !== tab, blank.url == nil, blank.localPinID == nil { discard(blank) }
        save()
        return true
    }

    /// Back to the open tab a tile or pin stands for, the page growing out of the tile or sliding over; false
    /// when none is open.
    func switchBack(to tab: BrowserTab?, leaving blank: BrowserTab?, from tile: CGRect? = nil) -> Bool {
        guard let tab else { return false }
        tabSwitch = TabSwitch(tab: tab, blank: blank, from: tile)
        return true
    }

    /// Drops the blank tab an open one was picked on, as selectTile does.
    func dropBlank(_ blank: BrowserTab?) {
        if let blank, blank.id != selectedID, blank.url == nil, blank.localPinID == nil { discard(blank) }
        save()
    }

    /// The open tab of a pin on this iPhone, if any.
    func tab(for pin: LocalPin) -> BrowserTab? {
        tabs.first { $0.localPinID == pin.id }
    }

    /// Ties a tab just opened from a tile to it, so the tile lights up and leads back here.
    func tie(_ tab: BrowserTab, toTile id: String) {
        guard !tab.isPrivate else { return }
        tab.tileID = id
        save()
    }

    func select(_ tab: BrowserTab) {
        selectedID = tab.id
        space = tab.spaceID
        // Selected already if it was unloaded in place, so the change of selection won't load it.
        tab.loadIfNeeded()
    }

    /// A window the page opened becomes a new tab in the opener's workspace, shown at once, as in Safari.
    func openPopup(from opener: BrowserTab, configuration: WKWebViewConfiguration, bySubframe: Bool) -> WKWebView {
        let tab = BrowserTab(popupWith: configuration, spaceID: opener.spaceID)
        tab.openerID = opener.id
        tab.openedBySubframe = bySubframe
        // The tap that opened it counts there too.
        tab.lastTap = opener.lastTap
        tab.takeUnaskedOpen(from: opener)
        // A window its opener writes itself loads no address of its own: it blocks as the opener's site does.
        ContentBlocker.shared.setBlocking(SiteSettings.shared.entry(for: opener.pageURL, isPrivate: opener.isPrivate).blockAds, for: tab.webView)
        tabs.append(tab)
        select(tab)
        save()
        return tab.webView
    }

    /// An address typed over a page's window that has no page yet: in a tab of its own, out of the opener's reach.
    func replacePopup(_ popup: BrowserTab, with url: URL) {
        open(url, in: popup.spaceID)
        discard(popup)
        save()
    }

    /// A page closed its own window: back to the tab that opened it, with nothing to undo.
    func closeFromPage(_ tab: BrowserTab) {
        guard let opener = tabs.first(where: { $0.id == tab.openerID }) else { return close(tab) }
        if selectedID == tab.id { select(opener) }
        discard(tab)
        save()
    }

    /// A link from another app, with Fir as the default browser: a new tab in front, never private. A default
    /// workspace takes it whatever is in front.
    func openLink(_ url: URL) {
        searchRequested = nil
        let space = defaultSpace ?? (selected.isPrivate ? nil : selected.spaceID)
        if UserDefaults.standard.bool(forKey: SettingsKey.openLinksInSheet, default: true) {
            // A second link takes the first one's place and keeps the workspace the user picked.
            let target = sheetPages.first.flatMap { $0.source == nil ? $0.target : nil } ?? .space(space)
            closeSheetPages()
            let tab = sheetTab(url, in: target.space)
            // A page could go round through an app that sends the user back here, so these ask first.
            tab.mayOpenAppUnasked = false
            sheetPages = [SheetPage(tab: tab, source: nil, target: target, home: .space(space))]
        } else {
            open(url, in: space)
            selected.mayOpenAppUnasked = false
        }
        linksOpened += 1
    }

    /// From the share extension's Open in Fir: the user chose Fir for this link, so it gets a tab.
    func openLinkAsTab(_ url: URL) {
        searchRequested = nil
        closeSheetPages()
        open(url, in: defaultSpace ?? (selected.isPrivate ? nil : selected.spaceID))
        // Any app can send this link, not only the extension.
        selected.mayOpenAppUnasked = false
        linksOpened += 1
    }

    /// A page for the link sheet: a full tab's web view, kept out of `tabs` until it is opened as one.
    func sheetTab(_ url: URL, in space: String?) -> BrowserTab {
        let tab = BrowserTab(url: url, spaceID: space, dataStore: dataStore(for: space))
        tab.model = self
        return tab
    }

    /// A long-pressed link, live in the sheet over its tab or over the glance it was pressed in.
    func glance(_ tab: BrowserTab, from source: BrowserTab) {
        // The delegate is async: a late press must not show a private page over the private lock.
        guard !(tab.isPrivate && privateLocked) else { return }
        // A glance's own glances go back to the tab the first one came from; over a link from another app, to none.
        let origin = isSheetPage(source) ? sheetPages.first { $0.tab === source }?.source : source
        sheetPages.last?.tab.existingWebView?.pauseAllMediaPlayback(completionHandler: nil)
        if sheetPages.count >= 5 { release(sheetPages.removeLast()) }
        sheetPages.append(SheetPage(tab: tab, source: origin, target: .space(source.spaceID), home: .space(source.spaceID),
                                    fromPeek: sheetPages.isEmpty && linkPeek != .none))
        // The peeking sheet stays up and grows into the glance.
        linkPeek = .none
    }

    func setTarget(_ target: SheetTarget, at depth: Int) {
        guard sheetPages.indices.contains(depth) else { return }
        sheetPages[depth].target = target
        // Links opened in new tabs from the page follow it there.
        if case .space(let space) = target, !sheetPages[depth].tab.isPrivate { sheetPages[depth].tab.move(to: space) }
    }

    /// Open on the top sheet page: into its target, then every sheet closes.
    func openSheetPage() {
        guard let page = sheetPages.last else { return }
        sheetPages.removeLast()
        closeSheetPages()
        switch page.target {
        case .thisTab:
            release(page)
            // Its tab may have gone meanwhile, archived or removed by sync: then the page opens beside.
            if let source = page.source, tabs.contains(where: { $0 === source }), let url = page.tab.pageURL ?? page.tab.url {
                select(source)
                source.load(url)
            } else if let url = page.tab.pageURL ?? page.tab.url {
                open(url, in: page.home.space)
            }
        case .space(let space):
            if !page.tab.isPrivate { page.tab.move(to: space) }
            tabs.append(page.tab)
            select(page.tab)
            save()
        }
    }

    /// Closes the sheet page at `depth` and those above it; their pages are dropped.
    func closeSheetPages(from depth: Int = 0) {
        guard depth < sheetPages.count else { return }
        sheetPages[depth...].forEach(release)
        sheetPages.removeSubrange(depth...)
    }

    private func release(_ page: SheetPage) {
        guard let webView = page.tab.existingWebView else { return }
        webView.stopLoading()
        webView.pauseAllMediaPlayback(completionHandler: nil)
        if webView.cameraCaptureState != .none { webView.setCameraCaptureState(.none, completionHandler: nil) }
        if webView.microphoneCaptureState != .none { webView.setMicrophoneCaptureState(.none, completionHandler: nil) }
        webView.removeFromSuperview()
    }

    /// Keeps the current page in front, as Safari's "Open in New Tab" does.
    func openInBackground(_ url: URL, in space: String?) {
        tabs.append(BrowserTab(url: url, spaceID: space, dataStore: dataStore(for: space)))
        save()
    }

    /// In the workspace the deck shows.
    func open(_ url: URL?) {
        open(url, in: space)
    }

    /// In exactly that workspace; nil is this iPhone's own tabs, never "the current one", which was
    /// Private for links from other apps arriving while a private tab was in front.
    /// `openedBy` is the tab an add-on opened it over, nil when the user did.
    func open(_ url: URL?, in spaceID: String?, openedBy opener: BrowserTab? = nil) {
        // A blank tab in front gives way to the page, as a pin's does; Close All left one beside it.
        let current = selected
        // Not a page's popup: it has no URL until its opener writes to it.
        let blank = url != nil && current.url == nil && current.openerID == nil && !current.isPinned
            && current.localPinID == nil && current.spaceID == spaceID ? current : nil
        let tab = BrowserTab(url: url, spaceID: spaceID, dataStore: dataStore(for: spaceID))
        if let opener {
            tab.takeUnaskedOpen(from: opener)
            // The add-on picked the address, not the tap.
            tab.linkSite = nil
        }
        tabs.append(tab)
        select(tab)
        if let blank { discard(blank) }
        save()
    }

    /// A blank tab, not yet in front: + or a swipe past the last tab slides it in, then selects it.
    func appendBlank(in spaceID: String?) -> BrowserTab {
        let tab = BrowserTab(url: nil, spaceID: spaceID, dataStore: dataStore(for: spaceID))
        tabs.append(tab)
        save()
        return tab
    }

    /// The tab closed last, kept whole with its history so the undo capsule can put it back.
    struct Undo {
        let tab: BrowserTab
        let index: Int
        let wasSelected: Bool
        /// The blank tab added because closing emptied its workspace or the browser.
        let placeholder: BrowserTab.ID?
        /// Puts back what closing took away outside this iPhone.
        var restore: (() -> Void)?
    }

    private(set) var undo: Undo?

    func onUndoClose(of tab: BrowserTab, _ restore: @escaping () -> Void) {
        if undo?.tab === tab { undo?.restore = restore }
    }

    /// Selects the neighbour in the same workspace that slides into the closed tab's slot, so the
    /// deck stays put. The deck keeps showing that workspace even when it empties.
    /// `clearing`: part of Close All emptying a Zen workspace, so no new tab is left and no unload is announced.
    func close(_ tab: BrowserTab, inPlace: Bool = false, clearing: Bool = false) {
        if let folder = zenFolder(of: tab), let zenTab = folder.tabs.first(where: { $0.id == tab.zenPinID }),
           let url = zenTab.url {
            unload(tab, to: zenTab, url: url, inPlace: inPlace, announced: !clearing)
            return
        }
        remember(tab)
        let wasSelected = selectedID == tab.id
        let siblings = neighbours(in: tab.spaceID, inPlace: inPlace).filter { $0.id == tab.id || !$0.isStandIn }
        guard let index = siblings.firstIndex(where: { $0.id == tab.id }),
              let position = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.removeAll { $0.id == tab.id }
        detach(tab)
        var placeholder: BrowserTab.ID?
        // A workspace keeps one regular tab, as Safari's tab groups do: closing its last one must not bring up
        // another workspace's tab, a private one, or a folder's page nobody opened. One gone from Zen may empty.
        let gone = isGone(tab.spaceID)
        let left = tabs.filter { !wasSelected || !$0.isStandIn }
        let emptied = tab.isPrivate ? left.isEmpty : gone ? !left.contains { !$0.isPrivate }
            : !clearing && !left.contains { $0.spaceID == tab.spaceID }
        if tabs.isEmpty || emptied {
            let space = tab.isPrivate || gone ? defaultSpace : tab.spaceID
            tabs.append(BrowserTab(url: nil, spaceID: space, dataStore: dataStore(for: space)))
            placeholder = tabs.last?.id
        }
        undo = Undo(tab: tab, index: position, wasSelected: wasSelected, placeholder: placeholder)
        endPrivateSessionIfDone()
        if wasSelected {
            let rest = neighbours(in: tab.spaceID, inPlace: inPlace).filter { !$0.isStandIn }
            let next = rest.isEmpty ? tabs.last { !$0.isPrivate && !$0.isStandIn } ?? tabs.last : rest[min(index, rest.count - 1)]
            selectedID = next?.id
            // Left on the emptied workspace, a page's next new tab would open there, even as private.
            if rest.isEmpty, !inPlace, let next { space = next.spaceID }
        } else if let placeholder, inPlace {
            // Closed in the overview with its workspace in view: its new tab opens all the same. Not for an add-on's
            // or a page's own close elsewhere.
            selectedID = placeholder
        }
        // The overview's switcher drops an emptied workspace Zen no longer lists, so the deck can't stay there.
        if gone, space == tab.spaceID, !tabs.contains(where: { $0.spaceID == space }) { space = defaultSpace }
        SessionStore.deleteSnapshot(for: tab.id)
        save()
    }

    /// A workspace Zen no longer lists, shown as Other Tabs.
    private func isGone(_ space: String?) -> Bool {
        guard let space, space != Self.privateSpace else { return false }
        return !zenSpaceIDs.contains(space)
    }

    /// Closed in the overview, the next card there is selected; closed from the page, the next one a bar swipe reaches.
    private func neighbours(in space: String?, inPlace: Bool) -> [BrowserTab] {
        inPlace ? overviewTabs(in: space) : tabs(in: space)
    }

    private func endPrivateSessionIfDone() {
        guard !tabs.contains(where: \.isPrivate) else { return }
        // A private glance would outlive its session, uncovered in the app switcher's screenshot.
        if let depth = sheetPages.firstIndex(where: \.tab.isPrivate) { closeSheetPages(from: depth) }
        privateStore = nil
        SiteSettings.shared.forgetPrivate()
        HTTPSOnly.forgetTemporary()
    }

    /// What Close All changes in a workspace: its tabs, less Zen folder tabs never opened.
    func closable(in space: String?) -> [BrowserTab] {
        tabs(in: space).filter { !$0.fromZenFolder || $0.wasOpened }
    }

    /// Closes every tab of a workspace. A Zen workspace goes back to its unopened state, as in Zen; the others keep one new tab.
    func closeAll(in space: String?) {
        // Only a workspace Zen still reports has an unopened state to show.
        guard let space, zenSpaceIDs.contains(space) else {
            for tab in tabs(in: space) { close(tab) }
            undo = nil
            return
        }
        let leaving = closable(in: space)
        guard !leaving.isEmpty else { return }
        // A tab from elsewhere goes in front: one of this workspace's would load. `space` stays, so the deck stays.
        if selected.spaceID == space {
            let elsewhere = tabs.last { !$0.isPrivate && $0.spaceID != space && (!$0.fromZenFolder || $0.wasOpened) }
            selectedID = (elsewhere ?? appendBlank(in: defaultSpace)).id
        }
        for tab in leaving { close(tab, clearing: true) }
        undo = nil
        save()
    }

    /// The workspace's tabs, other than the one in front, that hold a page Unload Other Tabs would drop.
    func unloadable(in space: String?) -> [BrowserTab] {
        tabs(in: space).filter { $0.id != selectedID && $0.canUnload }
    }

    /// Frees the memory of a workspace's background tabs; their cards stay and reload when opened.
    func unloadOthers(in space: String?) {
        let others = unloadable(in: space)
        guard !others.isEmpty else { return }
        stopMediaCapture(of: others)
        for tab in others { tab.unload() }
        save()
    }

    /// Puts the last closed tab back where it was, history included, and drops it from Recently Closed.
    func undoClose() {
        guard let undo else { return }
        self.undo = nil
        let tab = undo.tab
        // Unpinned while it was closed.
        if let pin = tab.localPinID, !localPins.contains(where: { $0.id == pin }) {
            tab.localPinID = nil
            tab.isPinned = false
        }
        // The blank tab closing left, unless it has been used since.
        let blank = tabs.first { $0.id == undo.placeholder && $0.url == nil }
        if let blank { tabs.removeAll { $0.id == blank.id } }
        tabs.insert(tab, at: min(undo.index, tabs.count))
        // The pull setting may have changed while it was closed.
        tab.applyPullSetting()
        if tab.isPrivate { privateStore = tab.webView.configuration.websiteDataStore }
        if undo.wasSelected || (blank != nil && selectedID == blank?.id) { select(tab) }
        // Only what `remember` added: a blank tab has no address, and nil matched an empty list's nil.
        if !tab.isPrivate, let url = tab.url, recentlyClosed.first?.url == url {
            recentlyClosed.removeFirst()
            storeRecentlyClosed()
        }
        // Closing deleted the saved card image; the tab still holds it.
        if let image = tab.snapshot, !tab.isPrivate { SessionStore.saveSnapshot(image, for: tab.id) }
        undo.restore?()
        save()
    }

    /// The undo window has passed.
    func dropUndo() { undo = nil }

    /// Leaving Fir locks private tabs, but not one held only for Undo: it would come back with no Face ID.
    func dropPrivateUndo() {
        if Self.locksPrivateTabs, undo?.tab.isPrivate == true { undo = nil }
    }

    static var locksPrivateTabs: Bool { UserDefaults.standard.bool(forKey: SettingsKey.lockPrivateTabs) }

    func lockPrivate() {
        if Self.locksPrivateTabs, tabs.contains(where: \.isPrivate) {
            privateLocked = true
            pausePrivateMedia()
            // A full-screen or picture in picture video plays in a window of its own, over the lock.
            for tab in livePages where tab.isPrivate { tab.existingWebView?.closeAllMediaPresentations(completionHandler: nil) }
            stopMediaCapture(of: tabs.filter(\.isPrivate))
            // A private glance would sit over the lock's cover.
            if let depth = sheetPages.firstIndex(where: \.tab.isPrivate) { closeSheetPages(from: depth) }
        }
    }

    /// Out of sight, a site keeps no camera or microphone: Fir shows no sign of it and may play audio in the background.
    func stopMediaCapture(of tabs: [BrowserTab]) {
        for case let webView? in tabs.map(\.existingWebView) {
            if webView.cameraCaptureState != .none { webView.setCameraCaptureState(.none, completionHandler: nil) }
            if webView.microphoneCaptureState != .none { webView.setMicrophoneCaptureState(.none, completionHandler: nil) }
        }
    }

    /// Media playing in the background shows its title on the Lock Screen, which Fir's lock doesn't cover.
    func pausePrivateMedia() {
        for tab in livePages where tab.isPrivate { tab.existingWebView?.pauseAllMediaPlayback(completionHandler: nil) }
    }

    func unlockPrivate() async {
        // The deck and the page each ask on appearing; one Face ID prompt is enough.
        guard privateLocked, !unlockingPrivate else { return }
        guard AppLock.isAvailable else { privateLocked = false; return }
        unlockingPrivate = true
        defer { unlockingPrivate = false }
        if await AppLock.authenticate(reason: String(localized: "Show private tabs")) { privateLocked = false }
    }

    /// Off a locked private page to this iPhone's newest tab, or a new one.
    func leavePrivate() {
        if let tab = tabs.last(where: { !$0.isPrivate && !$0.isStandIn }) {
            select(tab)
        } else {
            open(nil, in: defaultSpace)
        }
    }

    private(set) var archived: [ArchivedTab] = []

    private func saveArchive() {
        if !archivePending { ArchiveStore.save(archived) }
    }

    /// Archives and clears tabs nobody has looked at in the chosen time. The tab in front
    /// stays; private tabs close rather than being archived, and blank ones simply close.
    func sweepIdleTabs(now: Date = .now) {
        let archiveAfter = TabLifetime.archive.interval
        let clearAfter = TabLifetime.clear.interval
        var archiveChanged = false
        if let clearAfter, archiveAfter != nil {
            let before = archived.count
            archived.removeAll { now.timeIntervalSince($0.lastViewed) > clearAfter }
            archiveChanged = archived.count != before
        }
        guard let limit = archiveAfter ?? clearAfter else {
            if archiveChanged { saveArchive() }
            return
        }
        let idle = tabs.filter { $0.id != selectedID && !$0.isPinned && now.timeIntervalSince($0.lastViewed) > limit }
        for tab in idle {
            if archiveAfter != nil, !tab.isPrivate, let url = tab.url {
                archived.append(ArchivedTab(url: url, title: tab.title, spaceID: tab.spaceID, lastViewed: tab.lastViewed))
                archiveChanged = true
            } else if archiveAfter == nil {
                remember(tab)
            }
            discard(tab)
        }
        if archiveChanged { saveArchive() }
        if !idle.isEmpty { save() }
    }

    /// Opens an archived tab again in its workspace.
    func reopen(_ tab: ArchivedTab) {
        deleteArchived([tab.id])
        open(tab.url, in: tab.spaceID)
    }

    func deleteArchived(_ ids: [ArchivedTab.ID]) {
        archived.removeAll { ids.contains($0.id) }
        saveArchive()
    }

    /// Takes a tab away without the undo capsule or its haptic: for tabs Fir closes on its own.
    private func discard(_ tab: BrowserTab) {
        tabs.removeAll { $0.id == tab.id }
        detach(tab)
        if tabs.isEmpty { tabs = [BrowserTab()] }
        endPrivateSessionIfDone()
        SessionStore.deleteSnapshot(for: tab.id)
    }

    /// A tab leaving the list. Undo, or anything else holding it, keeps the web view alive: a call in it must not
    /// listen meanwhile.
    private func detach(_ tab: BrowserTab) {
        tab.stopUpgrade()
        tab.existingWebView?.stopLoading()
        stopMediaCapture(of: [tab])
        tab.existingWebView?.removeFromSuperview()
    }

    /// Opens a closed tab again in its workspace and drops it from the list.
    func reopen(_ closed: ClosedTab) {
        recentlyClosed.removeAll { $0.id == closed.id }
        storeRecentlyClosed()
        if let tile = closed.tile, selectTile(tile) { return }
        open(closed.url, in: closed.spaceID)
        if let tile = closed.tile { tie(selected, toTile: tile) }
    }

    private func remember(_ tab: BrowserTab) {
        guard !tab.isPrivate, let url = tab.url else { return }
        recentlyClosed.insert(ClosedTab(url: url, title: tab.title, spaceID: tab.spaceID, tile: tab.tileID, closedAt: .now), at: 0)
        recentlyClosed = Array(recentlyClosed.prefix(20))
        storeRecentlyClosed()
    }

    private func storeRecentlyClosed() {
        UserDefaults.standard.set(try? JSONEncoder().encode(recentlyClosed), forKey: Self.closedKey)
    }

    private func dataStore(for space: String?) -> WKWebsiteDataStore {
        guard space == Self.privateSpace else { return .default() }
        let store = privateStore ?? .nonPersistent()
        privateStore = store
        return store
    }

    func goBack() { selected.webView.goBack() }

    func goForward() { selected.webView.goForward() }

    /// Input with a scheme, or a dot and no spaces, is an address; anything else is a search query.
    static func url(from input: String, engine: SearchEngine, keywords: Bool = true) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        // A keyword first, as in Firefox: "g example.com" searches for it rather than opening it.
        if keywords, let quick = SearchSites.saved.quickSearch(text), let url = SearchEngine.url(fromTemplate: quick.site.template, query: quick.query) {
            return url
        }
        if !text.contains(" ") {
            if text.contains("://") {
                if let url = URL(string: text), url.host() != nil { return url }
            } else if let url = URL(string: "\(HTTPSOnly.isEnabled ? "http" : "https")://\(text)"), looksLikeSite(url) {
                // Plain under HTTPS-Only, which upgrades it, keeps local hosts on HTTP and can offer a fallback.
                return url
            }
        }
        return engine.url(for: text)
    }

    /// "3.14", "hello..." and "me@example.com" are searches; "localhost:8080" and "192.168.0.1" are addresses.
    private static func looksLikeSite(_ url: URL) -> Bool {
        guard url.user() == nil, let host = url.host()?.lowercased() else { return false }
        if host == "localhost" { return true }
        // An IPv6 address in its brackets.
        if host.contains(":") { return true }
        var labels = host.split(separator: ".", omittingEmptySubsequences: false)
        // A trailing dot is part of a full domain name.
        if labels.count > 2, labels.last?.isEmpty == true { labels.removeLast() }
        guard labels.count > 1, !labels.contains(where: \.isEmpty), let last = labels.last else { return false }
        if last.allSatisfy(\.isNumber) { return labels.count == 4 && labels.allSatisfy { UInt8($0) != nil } }
        return last.count > 1
    }
}

/// Opens sites over HTTPS only, asking before any falls back to plain HTTP.
@MainActor
enum HTTPSOnly {
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: SettingsKey.httpsOnly, default: true) }
    /// Sites the user let load over HTTP; kept, or every restored tab of one would ask at each launch.
    private static var allowed = Set(UserDefaults.standard.stringArray(forKey: allowedKey) ?? [])
    private static let allowedKey = "httpsOnlyAllowed"

    /// Never saved: choices from private tabs, and after a bad certificate, which someone on the network can fake.
    private static var allowedForNow = Set<String>()

    static func allow(_ host: String, permanently: Bool) {
        guard permanently else {
            allowedForNow.insert(host)
            return
        }
        allowed.insert(host)
        UserDefaults.standard.set(Array(allowed), forKey: allowedKey)
    }

    static func forgetTemporary() {
        allowedForNow = []
    }

    static func isCertificateFailure(_ error: any Error) -> Bool {
        let error = error as NSError
        return error.domain == NSURLErrorDomain && [
            NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate, NSURLErrorServerCertificateUntrusted,
            NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorServerCertificateNotYetValid,
        ].contains(error.code)
    }

    /// The https form of a plain address that should be upgraded; nil to load it as it is.
    static func upgrade(_ url: URL) -> URL? {
        guard isEnabled, url.scheme?.lowercased() == "http", let host = url.host(), !allowed.contains(host),
              !allowedForNow.contains(host),
              !isLocal(host), var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        components.scheme = "https"
        if components.port == 80 { components.port = nil }
        return components.url
    }

    /// Failures that mean the site has no working https, not that the network is down.
    static func isSecureFailure(_ error: any Error) -> Bool {
        let error = error as NSError
        guard error.domain == NSURLErrorDomain else { return false }
        return [NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate,
                NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot,
                NSURLErrorServerCertificateNotYetValid, NSURLErrorClientCertificateRejected,
                NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost, NSURLErrorTimedOut].contains(error.code)
    }

    /// The local network and this iPhone rarely have certificates; they stay on HTTP.
    private static func isLocal(_ host: String) -> Bool {
        if host.contains(":") {
            let address = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]")).lowercased()
            return address == "::1" || address.hasPrefix("fe80:") || address.hasPrefix("fc") || address.hasPrefix("fd")
        }
        if host == "localhost" || host.hasSuffix(".local") || !host.contains(".") { return true }
        let labels = host.split(separator: ".")
        let parts = labels.compactMap { Int($0) }
        // All four numeric: 10.1.2.3.example.com is a public name.
        guard labels.count == 4, parts.count == 4 else { return false }
        return parts[0] == 10 || parts[0] == 127 || (parts[0] == 192 && parts[1] == 168)
            || (parts[0] == 172 && (16...31).contains(parts[1])) || (parts[0] == 169 && parts[1] == 254)
    }
}

/// Experimental: a sideways swipe anywhere on a page goes back or forward, not only from the
/// screen's edge. It looks like WebKit's own edge swipe: the page follows the finger over the one it goes
/// to, drawn from the image kept when it was left. WebKit's edge swipe stays as it is.
@MainActor
final class SwipeAnywhere: NSObject, UIGestureRecognizerDelegate {
    private static let shared = SwipeAnywhere()
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: SettingsKey.swipeAnywhere) }

    private struct Transition {
        let container: UIView
        let page: UIView
        let target: UIView
        let shade: UIView
        let back: Bool
    }

    private var transition: Transition?

    static func attach(to webView: WKWebView) {
        let pan = UIPanGestureRecognizer(target: shared, action: #selector(pan(_:)))
        pan.delegate = shared
        webView.addGestureRecognizer(pan)
    }

    @objc private func pan(_ pan: UIPanGestureRecognizer) {
        guard let webView = pan.view as? WKWebView else { return }
        let width = webView.bounds.width
        let dx = pan.translation(in: webView).x
        switch pan.state {
        case .began:
            transition = begin(on: webView, back: pan.velocity(in: webView).x > 0)
            // The page mustn't scroll under a sideways swipe.
            webView.scrollView.panGestureRecognizer.isEnabled = false
            webView.scrollView.panGestureRecognizer.isEnabled = true
        case .changed:
            guard let transition else { return }
            layout(transition, progress: transition.back ? dx / width : -dx / width, width: width)
        case .ended, .cancelled, .failed:
            guard let transition else { return }
            self.transition = nil
            let progress = transition.back ? dx / width : -dx / width
            let speed = transition.back ? pan.velocity(in: webView).x : -pan.velocity(in: webView).x
            let commit = pan.state == .ended && (progress > 0.4 || speed > 600) && progress > 0
            UIView.animate(springDuration: 0.3, bounce: 0, initialSpringVelocity: max(0, speed / width)) {
                self.layout(transition, progress: commit ? 1 : 0, width: width)
            } completion: { _ in
                guard commit else { return transition.container.removeFromSuperview() }
                if transition.back { webView.goBack() } else { webView.goForward() }
                Self.reveal(transition, over: webView)
            }
        default:
            break
        }
    }

    /// Going back the page slides off right over the previous one; going forward the next one slides in.
    private func begin(on webView: WKWebView, back: Bool) -> Transition? {
        let list = webView.backForwardList
        guard let host = webView.superview, let page = webView.snapshotView(afterScreenUpdates: false),
              let item = back ? list.backItem : list.forwardItem else { return nil }
        let container = UIView(frame: webView.frame)
        container.clipsToBounds = true
        container.isUserInteractionEnabled = false
        let image = (webView.navigationDelegate as? BrowserTab)?.pageImages.object(forKey: item)
        let target = UIImageView(image: image)
        target.contentMode = .scaleAspectFill
        target.clipsToBounds = true
        target.backgroundColor = webView.underPageBackgroundColor
        target.frame = container.bounds
        page.frame = container.bounds
        let shade = UIView(frame: container.bounds)
        shade.backgroundColor = .black
        shade.isUserInteractionEnabled = false
        // The one on top casts a shadow over the one beneath, as in Safari.
        let top: UIView = back ? page : target
        top.layer.shadowColor = UIColor.black.cgColor
        top.layer.shadowOpacity = 0.25
        top.layer.shadowRadius = 12
        top.layer.shadowPath = UIBezierPath(rect: top.bounds).cgPath
        container.addSubview(back ? target : page)
        container.addSubview(shade)
        container.addSubview(top)
        host.insertSubview(container, aboveSubview: webView)
        let transition = Transition(container: container, page: page, target: target, shade: shade, back: back)
        layout(transition, progress: 0, width: container.bounds.width)
        return transition
    }

    private func layout(_ t: Transition, progress: CGFloat, width: CGFloat) {
        let p = min(max(progress, 0), 1)
        if t.back {
            t.page.transform = CGAffineTransform(translationX: p * width, y: 0)
            t.target.transform = CGAffineTransform(translationX: -(1 - p) * width * 0.3, y: 0)
        } else {
            t.target.transform = CGAffineTransform(translationX: (1 - p) * width, y: 0)
            t.page.transform = CGAffineTransform(translationX: -p * width * 0.3, y: 0)
        }
        t.shade.alpha = 0.18 * (t.back ? 1 - p : p)
    }

    /// The image stays over the page until WebKit has drawn it, then fades.
    private static func reveal(_ t: Transition, over webView: WKWebView) {
        Task { @MainActor in
            for _ in 0..<20 where webView.isLoading { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .milliseconds(80))
            UIView.animate(withDuration: 0.2) { t.container.alpha = 0 } completion: { _ in t.container.removeFromSuperview() }
        }
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard Self.isEnabled, transition == nil, let pan = gesture as? UIPanGestureRecognizer,
              let webView = pan.view as? WKWebView else { return false }
        let start = pan.location(in: webView).x
        let velocity = pan.velocity(in: webView)
        // Clearly sideways, towards a page there is, and clear of the edges WebKit's own swipe uses.
        guard abs(velocity.x) > abs(velocity.y) * 2, start > 30, start < webView.bounds.width - 30 else { return false }
        return velocity.x > 0 ? webView.canGoBack : webView.canGoForward
    }

    /// Alongside the page's own gestures, so pages keep working while it watches.
    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
/// A picture inside a pressed link, with the page that showed it, sent as the Referer when saving.
struct LinkImage {
    let url: URL
    let page: URL?
}

/// Follows one finger on a page without claiming it, to tell a held link lifted in place from one dragged away.
final class PressWatch: UIGestureRecognizer {
    private(set) var isDown = false
    private(set) var moved = false
    /// When the finger went down, to hold a long press to the system's own time.
    private(set) var downAt = ContinuousClock.now
    /// The finger left the glass in this press; a cancel, such as a sheet coming up, is no lift.
    private(set) var lifted = false
    var isStill: Bool { isDown && !moved }
    /// Runs when the finger lifts within a few points of where it went down; a move or a cancel drops it.
    var onLift: (() -> Void)?
    var onDown: (() -> Void)?
    /// Once per press: at a lift, a cancel, a second finger or a move.
    var onRelease: (() -> Void)?
    private var start = CGPoint.zero

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first, event.allTouches?.count == 1 else { return drop() }
        isDown = true
        moved = false
        downAt = .now
        lifted = false
        onLift = nil
        start = touch.location(in: view)
        onDown?()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first else { return }
        let point = touch.location(in: view)
        guard !moved, hypot(point.x - start.x, point.y - start.y) > 10 else { return }
        moved = true
        onLift = nil
        onRelease?()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        lifted = true
        let lift = onLift
        drop()
        lift?()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { drop() }

    private func drop() {
        if isDown, !moved { onRelease?() }
        isDown = false
        onLift = nil
        state = .failed
    }
}

/// A folder of this iPhone's own tabs, kept with the session.
struct LocalFolder: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
}

/// A pinned page of this iPhone's own tabs. Zen's pins live in Zen; these have nowhere else to live.
struct LocalPin: Codable, Identifiable, Hashable {
    var id = UUID()
    let url: URL
    let title: String
}

/// A folder as the deck shows it: one of Zen's, or one of this iPhone's (`local`).
struct DeckFolder: Hashable {
    let id: String
    let name: String
    let local: LocalFolder.ID?
}

extension BrowserTab {
    /// Opened from an essential or pinned tab Zen still has, so it is one already; once that tile goes, an
    /// ordinary tab whose menu offers them again.
    func isTile(in zen: ZenWorkspaces?) -> Bool {
        tileID.map { zen?.tileIDs.contains($0) == true } ?? false
    }
}

extension URL {
    /// What the bar names a page by: its host, or for a page with none the site that made it or its scheme, so it
    /// never passes for an empty tab.
    var displayHost: String {
        if let host = host(), !host.isEmpty { return host }
        let scheme = scheme?.lowercased() ?? ""
        if scheme == "blob", let inner = URL(string: String(absoluteString.dropFirst("blob:".count)))?.host(), !inner.isEmpty { return inner }
        return absoluteString.lowercased().hasPrefix("about:blank") ? "about:blank" : "\(scheme):"
    }

    /// Roughly the registrable domain, without the Public Suffix List: the last two labels, three under a
    /// country's co or com level. Pages on hosts like github.io count as one site.
    var registrableDomain: String? {
        guard let host = host()?.lowercased().trimmingCharacters(in: ["."]), !host.isEmpty else { return nil }
        let labels = host.split(separator: ".")
        guard !host.contains(":"), labels.count > 2, let top = labels.last, !top.allSatisfy(\.isNumber) else { return host }
        let shared: Set<Substring> = ["co", "com", "net", "org", "gov", "edu", "ac", "ne", "or", "go"]
        return labels.suffix(top.count == 2 && shared.contains(labels[labels.count - 2]) ? 3 : 2).joined(separator: ".")
    }
}
