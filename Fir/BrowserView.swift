import SwiftUI
import WebKit
import Translation

/// Root: the tab deck with the selected page layered over it. As in Safari, the live web view never
/// moves: transitions (to and from the deck, swiping between tabs) animate a snapshot of the page
/// while the web view stays put, hidden. Transforming the live view made WebKit re-lay out fixed
/// elements mid-animation and jump when it settled.
struct BrowserView: View {
    @Environment(BrowserModel.self) private var browser
    @Environment(\.horizontalSizeClass) private var widthClass
    /// The camera column's width beside the page; zero without one.
    @State private var railWidth: CGFloat = 0
    /// The web view's side insets within `page`: a notch side and the other on an iPhone on its side. The Duo's
    /// page already stops at its column.
    @State private var pageSides = EdgeInsets()
    /// The live start page's top inset; in landscape it also clears the bar, which its card copy doesn't.
    @State private var startPageTop: CGFloat = 0
    @State private var pageShown = true
    /// Shrink toward the card: 0 = full screen, 1 = card size and crop.
    private var progress: CGFloat { get { rise.progress } nonmutating set { rise.progress = newValue } }
    /// Translation applied after scaling; follows the finger, then carries the page onto its card.
    private var follow: CGSize { get { rise.follow } nonmutating set { rise.follow = newValue } }
    /// Global point the page scales about: where the finger grabbed it, or the screen's centre.
    private var anchor: CGPoint? { get { rise.anchor } nonmutating set { rise.anchor = newValue } }
    @State private var rise = PageRise()
    /// The card a new tab grows from, held for the whole transition: its own card is placed only later.
    @State private var heldCard: CGRect?
    /// `heldCard` is an essential's tile, not a card: no deck card lies beside it.
    @State private var growingFromTile = false
    /// Counts requests to close PageView's sheets, which only it can reach.
    @State private var sheetsDismissed = 0
    /// Tracked here, not in the login capsule: it appears after the keyboard's notification has passed.
    @State private var keyboardShown = false
    /// Landscape layout, kept here for what is drawn outside the content.
    @State private var barOnTop = false
    /// Horizontal travel of a bar swipe between tabs.
    @State private var swipeX: CGFloat = 0
    /// The snapshot standing in for the live page during a transition; nil shows the live page.
    @State private var cover: UIImage?
    /// The live page frozen at the start of a transition; preferred over `cover` while set.
    @State private var coverView: UIView?
    /// Left over a page until it has loaded, then faded out: its saved snapshot, or with none, its site's icon.
    @State private var veil: PageVeil?
    /// Whether a transition is running; the live page is hidden then, even without a snapshot.
    @State private var transitioning = false
    /// The transition's page when it had nothing of its own to show yet: called off, its picture goes back over it.
    @State private var awaitsPaint: BrowserTab.ID?
    /// The Zen workspace Close All clears once the page has closed into the deck.
    @State private var clearingSpace: String?
    /// The tab a committed swipe is sliding in, until it is in front.
    @State private var landing: BrowserTab?
    @State private var screen: CGRect = .zero
    @State private var cardFrames = CardFrames()
    /// What the deck's bar shows; the page's bar turns into it.
    @State private var overviewBar = OverviewBar()
    /// `overviewBar` as it is now; while a page opens that one holds still.
    @State private var deckBar = OverviewBar()
    /// The deck's settings sheet, and whether it opens on Workspaces.
    @State private var settings: SettingsSheet?
    @State private var showDownloads = false
    @State private var search: NewTabView.Mode?
    /// False until the launch has put a frame on screen: a picture of the screen taken before that is black.
    static private(set) var firstFrameShown = false
    /// Where sheets grow out of: the bar's menu button and address capsule.
    @Namespace private var sheetSource
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.tabLayout) private var tabLayout = TabLayout.deck
    /// A swipe past the last tab slid the new-tab page in; it slides back if the search is cancelled.
    @State private var swipedToNewTab = false
    /// A tab sliding in from outside the bar's order (+'s blank tab, one picked in search), its neighbour until it lands.
    @State private var incomingTab: BrowserTab?
    /// Done as the slide to a tab picked in search lands: drop the blank it left, save.
    @State private var onLanding: (() -> Void)?
    /// The page a tab picked by its tile grows over, frozen, until the tab has grown.
    @State private var pageBehind: (tab: BrowserTab, image: UIImage?, view: UIView?)?
    /// A lift toward the deck is under way; the tab moves to the deck's end once per lift.
    @State private var lifting = false
    /// A page is growing out of its card in the deck.
    @State private var opening = false
    /// Bumped when a transition starts. An older one's completion or delayed step then stands aside:
    /// a card tapped while the page still shrank opened, and the close's completion hid it again.
    @State private var transitionID = 0
    /// A released swipe is carrying the neighbour in: its capsule opens while it arrives.
    @State private var arriving = false
    /// The tab in front as a neighbour began to slide in, to tell another tab coming in front meanwhile.
    @State private var landingFrom: BrowserTab.ID?
    /// Bumped as a page starts back to the overview: a card pulled down to open it goes back in place first.
    @State private var returns = 0
    /// Counts bar swipes that switched tabs, for their haptic tick.
    @State private var swipeCommits = 0
    @AppStorage(SettingsKey.onboardingDone) private var onboardingDone = false
    @State private var onboardingRequested = false
    @AppStorage(SettingsKey.newTabStyle) private var newTabStyle = NewTabStyle.sheet
    @AppStorage(SettingsKey.fullWidthPages) private var fullWidthPages = true
    @State private var showWhatsNew = WhatsNew.isDue
    /// Stays true until the sheet is fully gone: another one asked for while it leaves would be lost.
    @State private var whatsNewPending = WhatsNew.isDue
    /// A voice search waiting for the unlock and the microphone prompt.
    @State private var voiceRequest: Task<Void, Never>?
    @State private var microphoneRefused = false

    /// A tab without a page is on screen, nothing over it: search opens, as there is nothing else to do.
    /// Not while Undo is offered, which the sheet would cover, nor in a page's popup: its page is coming,
    /// and search over it held up sign-in windows.
    private var blankShown: Bool {
        pageShown && !transitioning && browser.selected.url == nil && browser.selected.openerID == nil && browser.undo == nil
            && onboardingDone && !whatsNewPending && newTabStyle == .sheet
    }

    // Safari's curve: a quick start and a soft settle, full screen in about 0.2 s on a 2026 recording.
    // A fixed-duration ease felt even-paced.
    private let settle = Animation.spring(response: 0.34, dampingFraction: 0.88)
    private let swipeCommit = Animation.spring(response: 0.32, dampingFraction: 0.92)
    /// How much lower the live start page sits than its card copy: in landscape it clears the bar. The search
    /// sheet mode's sprig ignores the bar.
    private var startPageDrop: CGFloat { newTabStyle == .page ? max(0, startPageTop - pageSides.top) : 0 }
    /// Growing a page out of its card and shrinking it back; Reduce Motion cuts straight to the end.
    private var cardMorph: Animation? { reduceMotion ? nil : settle }
    static let swipeGap: CGFloat = 10
    /// The bottom bar's height and a gap.
    private static let barClearance: CGFloat = 56

    /// Where the page is drawn: beside a camera column it stops at the column, so transitions drawn to
    /// the screen's width jumped as they began and landed off their card.
    private var page: CGRect {
        CGRect(x: screen.minX, y: screen.minY, width: screen.width - (fullWidthPages ? 0 : railWidth),
               height: screen.height)
    }

    /// A camera column down one side only, as on both of the iPhone Duo's screens: Apple lays bars out
    /// beside it, so the buttons move there. A notched iPhone on its side has both sides inset.
    static func sideRail(_ insets: EdgeInsets) -> Bool {
        insets.trailing >= 40 && insets.leading < 20
    }

    /// A narrow Split View column stays as on an iPhone.
    private var padToolbar: Bool { UIDevice.current.userInterfaceIdiom == .pad && widthClass == .regular }

    /// An iPad keeps the bar at the top upright too, as Safari does there.
    private func barAtTop(_ safeInsets: EdgeInsets) -> Bool {
        (screen.width > screen.height || padToolbar) && !Self.sideRail(safeInsets)
    }

    /// With the bar at the bottom, search needs no sheet: Start Page style edits the address in the bar, as in
    /// Safari, and the rest goes in the panel on the keyboard. A bar at the top keeps the sheet.
    static func searchLayout(_ mode: NewTabView.Mode?, style: NewTabStyle, barOnTop: Bool) -> NewTabView.Layout {
        if barOnTop { return .sheet }
        return mode == .edit && style == .page ? .bar : .panel
    }

    var body: some View {
        // Read outside the ignored safe area: inside it the insets come back as zero. Without the
        // keyboard, which would lift the bar and resize the page while the find bar is open.
        GeometryReader { geo in
            content(safeInsets: geo.safeAreaInsets)
        }
        .ignoresSafeArea(.keyboard)
        // Outside the keyboard-ignoring area, so it sits on top of the keyboard.
        .overlay(alignment: .bottom) {
            // Only over its page: on the deck it covered the switcher.
            if pageShown, !transitioning, !(browser.selected.isPrivate && browser.privateLocked) {
                PasswordFillBar(autofill: .shared, webView: browser.selected.webView)
                    // A focused field doesn't always raise the keyboard, and then the capsule sat on the bar.
                    .padding(.bottom, keyboardShown || barOnTop ? 0 : Self.barClearance)
                    .animation(.snappy, value: PasswordAutofill.shared.offer?.host)
                    .animation(.snappy, value: keyboardShown)
            }
        }
        // Outside the keyboard-ignoring area too, so the field rides on the keyboard.
        .overlay { inlineSearchView }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardShown = false
        }
        .modifier(SavePasswordAlert(inFront: browser.sheetPages.isEmpty))
        .sheet(isPresented: $showDownloads) { NavigationStack { DownloadsView() } }
        .haptic(.selection, trigger: swipeCommits)
    }

    /// The one place that decides it: the page view takes this value, so overlay and sheet never disagree.
    private var searchLayout: NewTabView.Layout {
        Self.searchLayout(search, style: newTabStyle, barOnTop: barOnTop)
    }

    /// Search without a sheet: in the bar's place, the page view hiding its bar meanwhile, or the panel, over
    /// the deck too. A locked private page's address must not show.
    @ViewBuilder private var inlineSearchView: some View {
        if let search, searchLayout != .sheet, pageShown || searchLayout == .panel,
           !(search == .edit && browser.selected.isPrivate && browser.privateLocked) {
            // The field has come down onto the bar's place, laid out alike: swapped in one frame. A cross-fade
            // showed both glasses at once, a blink.
            // The page steps back as under the sheet, by the same rules as `recede()`.
            NewTabView(mode: search, layout: searchLayout, recedes: pageShown && !swipedToNewTab && !reduceMotion,
                       onOpen: showPageAtOnce) { self.search = nil }
                .id(search.id)
                .transition(.identity)
        }
    }


    private func content(safeInsets: EdgeInsets) -> some View {
        ZStack {
            TabSwitcherView(
                hiddenTab: pageShown ? browser.selectedID : nil,
                coveredTabs: Set(deckNeighbours.map(\.tab.id)),
                onCardFrame: { cardFrames.all[$0] = $1 },
                onOpen: { openPage() },
                onOpenFrom: { openPage(from: $0) },
                onNewTab: startNewTab,
                onSettings: { settings = .main },
                onEditWorkspaces: { settings = .workspaces },
                railWidth: railWidth,
                underColumn: fullWidthPages && railWidth > 0,
                sheetSource: sheetSource,
                holdsPosition: opening,
                returns: returns,
                onBar: {
                    deckBar = $0
                    // A workspace's first tab brings the deck a More button: its drop popped into the opening bar.
                    if !opening { overviewBar = $0 }
                }
            )
            .equatable()
            .onChange(of: opening) { if !$1 { overviewBar = deckBar } }
            // While a page grows or settles it takes no touches, and they fell through to the card under it.
            .allowsHitTesting(!pageShown || rise.started)
            // The root ignores the safe area for the page; the deck's bars still need it.
            .safeAreaPadding(fullWidthPages && railWidth > 0
                             ? EdgeInsets(top: safeInsets.top, leading: safeInsets.leading, bottom: safeInsets.bottom, trailing: 0)
                             : safeInsets)
            // A dimming layer, not the deck's opacity: fading the deck re-rendered all its shadows and
            // glass off screen on every frame of the transition.
            .overlay {
                Observing { Color.black.opacity(pageShown ? 0.7 * (1 - progress) : 0) }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            PageView(
                search: $search,
                searchLayout: searchLayout,
                sheetSource: sheetSource,
                liveHidden: transitioning,
                inFront: pageShown,
                sheetsDismissed: sheetsDismissed,
                // From a tile the page grows over another page, not out of the overview.
                rise: rise,
                fromTile: pageBehind != nil,
                lifting: lifting,
                liftCommit: Self.liftCommit / max(1, screen.height * Self.liftReach),
                overviewBar: overviewBar,
                swipeX: swipeX,
                pageWidth: page.width,
                safeInsets: safeInsets,
                swipeNeighbour: swipeNeighbour,
                swipeOpensNewTab: swipeOpensNewTab,
                arriving: arriving,
                transitionLayer: AnyView(Observing { transitionLayer }),
                onLift: lift,
                onLiftEnd: endLift,
                onSwipe: swipe,
                onSwipeEnd: endSwipe,
                onShowTabs: closePage,
                onCloseAll: closeAllFromPage,
                onSearchOpen: showPageAtOnce,
                onSearchLeave: unrecede,
                onStartPageTop: { startPageTop = $0 },
                onNewTab: startNewTab
            )
            // Here, not on the body: one more modifier there was too much for the type checker.
            .onChange(of: browser.tabSwitch?.tab.id) { takeTabSwitch() }
            // Its page died in front and loads again: its picture stands in meanwhile, as after a launch.
            .onChange(of: browser.selected.hasPainted) {
                let tab = browser.selected
                guard !tab.hasPainted, pageShown, !transitioning, veil == nil, let image = tab.snapshot else { return }
                // One of the page before would stand under this page's address: the site's icon instead.
                reveal(tab, showing: tab.snapshotURL == tab.pageURL ? image : nil)
            }
            // VoiceOver read the page on under the lock. A plain false here would undo what the opacity below hides.
            .accessibilityHidden(!pageShown || browser.selected.isPrivate && browser.privateLocked)
            .overlay {
                if browser.selected.isPrivate, browser.privateLocked {
                    PrivateLockedPage(offersLeave: true)
                        .background(.ultraThickMaterial)
                        .environment(\.colorScheme, .dark)
                        .ignoresSafeArea()
                }
            }
            // Always in the hierarchy, only hidden behind the deck, so the web views stay attached.
            .opacity(pageShown ? 1 : 0)
            .allowsHitTesting(pageShown)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            // Turned or resized under the search sheet, the stepped-back picture no longer fits the screen.
            if $0.size != screen.size { ScreenRecess.dropNow() }
            screen = $0
            rise.commit = Self.liftCommit / max(1, screen.height * Self.liftReach)
        }
        // Beside a camera column the bars go in the column, so the Duo's wide inner screen keeps the
        // upright layout, as the HIG asks: the buttons stay put when the phone opens.
        .environment(\.isLandscape, screen.width > screen.height && !Self.sideRail(safeInsets))
        .environment(\.isWideScreen, screen.width > screen.height)
        // Read in the same pass, not from barOnTop: that state lags a frame behind a turn.
        .environment(\.isBarOnTop, barAtTop(safeInsets))
        .environment(\.isPadToolbar, padToolbar)
        .environment(\.sheetsCentered, padToolbar)
        .onChange(of: barAtTop(safeInsets), initial: true) { barOnTop = $1 }
        .onChange(of: Self.sideRail(safeInsets) ? safeInsets.trailing : 0, initial: true) { railWidth = $1 }
        .onChange(of: [safeInsets.top, safeInsets.leading, Self.sideRail(safeInsets) ? 0 : safeInsets.trailing],
                  initial: true) {
            pageSides = EdgeInsets(top: $1[0], leading: $1[1], bottom: 0, trailing: $1[2])
        }
        // Over the bottom bar, on the page and on the deck.
        .overlay(alignment: .bottom) {
            UndoCloseCapsule()
                .padding(.bottom, safeInsets.bottom + 72)
        }
        .ignoresSafeArea()
        // An item, not a flag: a flag read only in the sheet's closure reached it stale.
        .sheet(item: $settings, onDismiss: {
            if onboardingRequested {
                onboardingRequested = false
                onboardingDone = false
            }
        }) { sheet in
            SettingsView(onOpenPage: showPageAtOnce, onShowOnboarding: { onboardingRequested = true },
                         opensWorkspaces: sheet == .workspaces)
                .environment(\.hasSideColumn, railWidth > 0)
                .modifier(ZoomFromSource(id: "settings", namespace: sheetSource))
        }
        .sheet(isPresented: $showWhatsNew, onDismiss: { whatsNewPending = false }) {
            WhatsNewView().onAppear(perform: WhatsNew.markSeen)
        }
        .haptic(.impact(weight: .light), trigger: search) { old, new in old == nil && new != nil }
        .onChange(of: search) { old, new in
            browser.isSearching = new != nil
            if old == nil, new != nil, searchLayout == .sheet { recede() }
            guard search == nil else { return }
            unrecede()
            // A cancelled new-tab search mustn't leave the deck on another workspace than the page's.
            if pageShown { browser.space = browser.selected.spaceID }
            guard swipedToNewTab else { return }
            swipedToNewTab = false
            let id = transitionID
            withAnimation(cardMorph) { swipeX = 0 } completion: { if id == transitionID { settleBack() } }
        }
        .onAppear {
            if !Self.firstFrameShown {
                DispatchQueue.main.async {
                    Self.firstFrameShown = true
                    // Held back for a sheet opened by the launch itself.
                    if search != nil, searchLayout == .sheet { recede() }
                }
            }
            browser.settleOverviewOrder()
            // The tab shown at launch is restored and still loading.
            if !browser.selected.hasPainted, let image = browser.selected.snapshot { reveal(browser.selected, showing: image) }
        }
        .onChange(of: browser.searchRequested, initial: true) { takeSearchRequest() }
        .onChange(of: requestsWait) { takeSearchRequest() }
        // Coming back is no request to listen.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            dropVoiceRequest()
            if browser.searchRequested == .voice { browser.searchRequested = nil }
            // Private tabs lock now, and what was typed for one must not be there without Face ID. Fir's own lock covers it.
            if BrowserModel.locksPrivateTabs, !AppLock.isEnabled, search == .newTab(space: BrowserModel.privateSpace) { search = nil }
        }
        .alert("Fir Can't Use the Microphone", isPresented: $microphoneRefused) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Type Instead", role: .cancel) { openSearch(.tab) }
        } message: {
            Text("To search by voice, allow the microphone in Settings.")
        }
        // From the deck too: the new tab's page shows, not just its card.
        .onChange(of: browser.linksOpened) {
            dropVoiceRequest()
            dismissSheets()
            search = nil
            showPageAtOnce()
        }
        // A restored tab's snapshot is held over it until it paints; another tab must not show under it.
        .onChange(of: browser.selectedID) {
            veil = nil
            // Another tab came in front while a swipe still landed its own: a popup, a link, a key command.
            if landing != nil, browser.selectedID != landingFrom { return showPageAtOnce() }
            guard pageShown, !transitioning else { return }
            browser.settleOverviewOrder()
            // Picked without a transition (iPad tab strip, a key command): its picture stands in until it paints.
            if !browser.selected.hasPainted, let image = browser.selected.snapshot { reveal(browser.selected, showing: image) }
        }
        // Like Safari: closing the last tab in the deck goes on into the new tab left in its place.
        .onChange(of: browser.undo?.placeholder) { _, placeholder in
            guard let placeholder, !pageShown, browser.selectedID == placeholder else { return }
            Task {
                // After the closed card has left.
                try? await Task.sleep(for: .milliseconds(400))
                guard !pageShown, browser.selectedID == placeholder, browser.selected.url == nil else { return }
                openPage()
            }
        }
        // On arrival only: a dismissed search stays down, leaving the deck and settings reachable.
        .onChange(of: blankShown, initial: true) {
            if blankShown, search == nil, settings == nil { search = .newTab(space: browser.space) }
        }
    }

    private func dropVoiceRequest() {
        voiceRequest?.cancel()
        browser.voiceRequested = false
    }

    /// What a search request may have to wait for.
    private var requestsWait: Bool { whatsNewPending || scenePhase != .active }

    private func takeSearchRequest() {
        guard !whatsNewPending, let request = browser.searchRequested else { return }
        // Private is covered until Fir is in front: asked for from outside, the cover flashed over the page.
        guard request != .privateTab || !requestsWait else { return }
        browser.searchRequested = nil
        dropVoiceRequest()
        dismissSheets()
        // A search would open under the link sheet, listening unseen.
        if request != .address { browser.closeSheetPages() }
        guard request == .voice else { return openSearch(request) }
        guard onboardingDone else { return }
        voiceRequest = Task {
            let refusedBefore = VoiceSearch.isRefused
            guard await VoiceSearch.clearTheWay(), !Task.isCancelled else { return }
            if refusedBefore {
                // An alert can't come up from under an open sheet.
                if search != nil {
                    search = nil
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                }
                return microphoneRefused = true
            }
            // Refused just now: they know why, so the search opens for typing.
            browser.voiceRequested = !VoiceSearch.isRefused
            openSearch(.voice)
        }
    }

    /// A link or search from outside the app goes in front, not behind whatever sheet was left open.
    private func dismissSheets() {
        settings = nil
        showDownloads = false
        sheetsDismissed += 1
    }

    /// A new tab asked for from outside, in Private or else the current tab's workspace; a search
    /// already open switches over.
    private func openSearch(_ request: BrowserModel.SearchRequest) {
        FrameMeter.mark("open search")
        if request == .address {
            // A locked private page's address must not show: the sheet would sit over its cover.
            if !(browser.selected.isPrivate && browser.privateLocked) { search = .edit }
            return
        }
        if request == .privateTab {
            browser.space = BrowserModel.privateSpace
        } else if browser.space == BrowserModel.privateSpace {
            browser.space = browser.selected.isPrivate ? browser.defaultSpace : browser.selected.spaceID
        }
        // The sheet stands in while a search is open, a transition runs, or restore would drop the blank tab.
        if request == .newTab, search == nil, !transitioning, !browser.restorePending { return startNewTab() }
        search = .newTab(space: browser.space)
    }

    // MARK: - Transition layer

    /// The page as an image, cropped and scaled onto its card for the deck transitions, or sliding next
    /// to the neighbouring tab for a swipe.
    @ViewBuilder private var transitionLayer: some View {
        if transitioning {
            let card = currentCard
            let k = cardScale(card)
            let a = anchor ?? CGPoint(x: page.midX, y: page.midY)
            let swipeRadius = min(abs(swipeX) / 2, 48)
            ZStack(alignment: .topLeading) {
                if let behind = pageBehind {
                    PageImage(image: behind.image, view: behind.view, host: behind.tab.isPrivate ? nil : behind.tab.url?.host(),
                              blank: behind.tab.url == nil, space: behind.tab.spaceID, offset: behind.tab.startPageOffset,
                              failed: behind.tab, sides: pageSides, sideFill: behind.tab.drawnSideFill, blankDrop: startPageDrop)
                        .frame(width: page.width, height: page.height)
                        .transition(.identity)
                }
                if swipeOpensNewTab {
                    NewTabPlaceholder(spaceID: browser.selected.spaceID)
                        .frame(width: page.width, height: page.height)
                        .clipShape(.rect(cornerRadius: swipeRadius, style: .continuous))
                        .offset(x: swipeX + page.width + Self.swipeGap)
                } else if swipeX != 0, let neighbour = swipeNeighbour {
                    PageImage(image: neighbour.snapshot, host: neighbour.isPrivate ? nil : neighbour.url?.host(),
                              blank: neighbour.url == nil, space: neighbour.spaceID, offset: neighbour.startPageOffset,
                              failed: neighbour, sides: pageSides, sideFill: neighbour.sideFill,
                              blankDrop: startPageDrop)
                        .frame(width: page.width, height: page.height)
                        .clipShape(.rect(cornerRadius: swipeRadius, style: .continuous))
                        .offset(x: swipeX + (swipeX > 0 ? -1 : 1) * (page.width + Self.swipeGap))
                        // Inserted within a slide's animation, not a drag, it faded in over the deck.
                        .transition(.identity)
                }
                PageImage(image: cover, view: coverView, host: browser.selected.isPrivate ? nil : browser.selected.url?.host(),
                          blank: browser.selected.url == nil, space: browser.selected.spaceID,
                          offset: browser.selected.startPageOffset, failed: browser.selected,
                          sides: pageSides, sideFill: browser.selected.drawnSideFill, progress: progress,
                          blankDrop: startPageDrop, iconLift: max(0, page.height - card.height / k) / 2 * progress)
                    .frame(width: page.width, height: page.height)
                    .clipShape(PageMask(progress: progress, minRadius: swipeRadius, crop: CGSize(width: card.width / k, height: card.height / k), scale: k,
                             cardRadius: cardRadius))
                    // The card's shadow, growing in as the page shrinks: without it the shadow blinked out
                    // while the page moved. Divided by the scale, so it lands at the card's size.
                    .background {
                        let scale = 1 + (k - 1) * progress
                        PageMask(progress: progress, minRadius: swipeRadius, crop: CGSize(width: card.width / k, height: card.height / k), scale: k,
                             cardRadius: cardRadius)
                            .fill(.black)
                            .shadow(color: .black.opacity(0.25 * progress), radius: 18 / scale, x: -6 / scale, y: 8 / scale)
                    }
                    .scaleEffect(1 + (k - 1) * progress,
                                 anchor: UnitPoint(x: a.x / max(page.width, 1), y: a.y / max(page.height, 1)))
                    .offset(follow)
                    .offset(x: swipeX)
                // The later card, or folder pile, slides in over the shrinking page as the deck layers it:
                // landing on top of it, the page then dropped under it at once. Dimmed like the deck.
                if let front = deckNeighbours.first?.frame {
                    ForEach(Array(deckNeighbours.enumerated().reversed()), id: \.element.tab.id) { depth, card in
                        CardImage(tab: card.tab, width: card.frame.width, height: card.frame.height)
                            // A dimming layer like the deck's, not colour filters, which render in an extra
                            // off-screen pass.
                            .overlay {
                                RoundedRectangle(cornerRadius: 34, style: .continuous)
                                    .fill(.black.opacity((pageShown ? 0.7 * (1 - progress) : 0) + Double(depth) * 0.04))
                            }
                            .offset(x: card.frame.minX - page.minX + (1 - progress) * (page.maxX - front.minX),
                                    y: card.frame.minY - page.minY)
                    }
                }
            }
            .frame(width: page.width, height: page.height, alignment: .topLeading)
            // Cut at the camera column as the deck is: the next card waited on the column and vanished there.
            .clipped()
            .allowsHitTesting(false)
            .transition(.identity)
        } else if let veil {
            PageImage(image: veil.image, host: veil.host, sides: pageSides, sideFill: browser.selected.drawnSideFill)
                .frame(width: page.width, height: page.height)
                // Faded by opacity, then removed: an opacity transition here cut out in one frame.
                .opacity(veil.fading ? 0 : 1)
                // Over the icon, a tap would land on a page the user can't see yet.
                .allowsHitTesting(veil.image == nil && !veil.fading)
        }
    }

    /// Freezes the page into its snapshot and hides the live view; the start of every transition.
    private func beginTransition() {
        // A close, swipe or lift during a grow from a tile: the left page must not show under it.
        pageBehind = nil
        // Called off by another transition, as the page it was waiting for never closed.
        clearingSpace = nil
        guard !transitioning else { return }
        transitionID += 1
        let standing = veil.flatMap { $0.fading ? nil : $0 }
        // A page already painted counts too: its process can die under the gesture, and it would come back blank.
        awaitsPaint = standing == nil && !browser.selected.hasPainted ? nil : browser.selectedID
        veil = nil
        browser.selected.stopScrolling()
        // A start page caught mid-glide: the copy shows where it is now, and the page stops there.
        if browser.selected.url == nil { browser.selected.startPageOffset = browser.selected.liveStartPageOffset }
        ZoomFromSource.landLeavingSheet(in: browser)
        coverView = browser.selected.liveSnapshot()
        // The icon stood in because the saved picture is of another page.
        cover = standing != nil && standing?.image == nil ? nil : browser.selected.snapshot
        // Always: a video, a dismissed sheet or an inner scroll changes the page without moving its scroll
        // view. A page still loading keeps its saved image.
        if browser.selected.snapshot == nil || browser.selected.hasPainted { browser.selected.refreshSnapshot() }
        transitioning = true
    }

    private func endTransition() {
        transitioning = false
        // Released here too: cleared mid-shrink, the deck recentred at once under the landing page.
        opening = false
        cover = nil
        coverView = nil
        anchor = nil
        follow = .zero
        heldCard = nil
        growingFromTile = false
        pageBehind = nil
        // The overview's order moves only under the page.
        if pageShown { browser.settleOverviewOrder() }
    }

    /// A gesture called off leaves the screen as it was: a page still behind its picture goes back there, one
    /// already readable while it loads stays bare.
    private func settleBack() {
        let tab = browser.selected
        if awaitsPaint == tab.id, !tab.hasPainted { reveal(tab, showing: cover) } else { endTransition() }
    }

    // MARK: - Deck transitions

    /// The cards the deck lays over the selected one's right edge, front first: one card, or a folder's
    /// pile as deep as the deck shows it.
    private var deckNeighbours: [(tab: BrowserTab, frame: CGRect)] {
        // The grid lays no card over another: there a cell from the row above, by its x alone, slid across the page.
        guard transitioning, swipeX == 0, !swipeOpensNewTab, tabLayout != .grid, !growingFromTile else { return [] }
        let card = currentCard
        // Deck order puts a stack's front card first, then its deeper ones.
        return Array(browser.overviewTabs(in: browser.selected.spaceID)
            .compactMap { tab in cardFrames.all[tab.id].map { (tab: tab, frame: $0) } }
            .filter { $0.tab.id != browser.selectedID && $0.frame.minX > card.minX + 1 && $0.frame.minX < card.maxX }
            .prefix(4))
    }

    private var cardRadius: CGFloat { tabLayout == .grid ? TabGrid.radius : 34 }

    private var currentCard: CGRect {
        heldCard ?? cardFrames.all[browser.selectedID ?? UUID()] ?? Self.fallbackCard(in: page)
    }

    /// Covers the card both ways, cropped top-left like the card's picture: by width alone, a landscape page
    /// showed black below.
    private func cardScale(_ card: CGRect) -> CGFloat {
        max(card.width / max(page.width, 1), card.height / max(page.height, 1))
    }

    /// The translation that, with the page scaled about `anchor`, lands it exactly on its card.
    private func followOntoCard(anchor a: CGPoint) -> CGSize {
        let card = currentCard
        let k = cardScale(card)
        return CGSize(width: card.minX - page.minX - (a.x - page.minX) * (1 - k),
                      height: card.minY - page.minY - (a.y - page.minY) * (1 - k))
    }

    /// Live drag: the grabbed point stays under the finger while the page shrinks with upward travel.
    private func lift(translation: CGSize, start: CGPoint) {
        // Not keyed on `transitioning`: after a bar swipe it stays set while the new tab loads.
        if !lifting {
            // Lifted during a swipe's landing: the tab sliding in is the one that goes up.
            land()
            lifting = true
            transitionID += 1
        }
        beginTransition()
        let up = max(0, -translation.height)
        // Matched to a Safari recording: about 40% of the screen height of travel reaches card size,
        // and the page rises at half finger speed so its top stays on screen while it shrinks.
        withAnimation(.interactiveSpring) {
            anchor = start
            progress = min(up / (screen.height * Self.liftReach), 1)
            follow = CGSize(width: translation.width,
                            height: translation.height < 0 ? translation.height * 0.5 : translation.height / 3)
        }
    }

    /// The share of the screen's height that shrinks the page to its card.
    private static let liftReach: CGFloat = 0.4
    /// Let go past this many points, the page goes to the deck.
    private static let liftCommit: CGFloat = 70

    private func endLift(translation: CGSize, predicted: CGSize) {
        lifting = false
        // Raised, then flung back down: called off, however high it got.
        let flungBack = predicted.height - translation.height > 150
        if (-translation.height > Self.liftCommit && !flungBack) || -predicted.height > 260 {
            closePage()
        } else {
            // Retargeting the in-flight interactive spring keeps the finger's velocity.
            let id = transitionID
            withAnimation(settle) { progress = 0; follow = .zero } completion: {
                guard id == transitionID else { return }
                settleBack()
            }
        }
    }

    /// From its card, or from `source` for a tab that has none yet, as an essential's tile.
    private func openPage(from source: CGRect? = nil) {
        FrameMeter.mark("open page")
        CardMenuHost.finishLanding()
        let a = CGPoint(x: page.midX, y: page.midY)
        if let source {
            heldCard = source
            growingFromTile = true
        }
        cover = browser.selected.snapshot
        // Drawn over the image: a card tapped during a shrink would grow with the old page's picture.
        coverView = nil
        awaitsPaint = browser.selectedID
        transitioning = true
        anchor = a
        progress = 1
        follow = followOntoCard(anchor: a)
        pageShown = true
        opening = true
        transitionID += 1
        let id = transitionID
        let start = ContinuousClock.now
        // Let the deck lay out the card first so the page grows out of its real frame.
        Task {
            await Task.yield()
            LeavingMenu.hide()
            withAnimation(cardMorph) { progress = 0; follow = .zero } completion: {
                // A close during the grow keeps the deck still until the page is back on its card.
                guard id == transitionID else { return }
                opening = false
                reveal(browser.selected, showing: cover, openedAt: start)
            }
        }
    }

    /// Ends a transition onto a tab, leaving what it showed (`image`, or with none the site's icon) over a page
    /// not yet drawn, then fading it: no white flash.
    private func reveal(_ tab: BrowserTab, showing image: UIImage?, openedAt start: ContinuousClock.Instant? = nil) {
        // A failed page never paints. The icon fades in front of a painted page too: cut out, it read as a jerk.
        guard tab.loadFailure == nil, image == nil ? tab.url != nil : !tab.hasPainted else { endTransition(); return }
        let host = image == nil && !tab.isPrivate ? tab.url?.host() : nil
        let shown = PageVeil(image: image, host: host)
        veil = shown
        endTransition()
        Task {
            // Its error screen is drawn under the veil.
            for _ in 0..<40 where !tab.hasPainted && tab.loadFailure == nil && veil?.id == shown.id {
                try? await Task.sleep(for: .milliseconds(100))
            }
            // The icon stays at least half a second from the tap: swapped for a page sooner, it read as a jerk.
            if image == nil, tab.loadFailure == nil, let start { try? await Task.sleep(until: start + .milliseconds(500)) }
            // A later veil is that page's own to lift.
            guard veil?.id == shown.id else { return }
            withAnimation(.easeOut(duration: 0.3)) { veil?.fading = true } completion: {
                if veil?.id == shown.id { veil = nil }
            }
        }
    }

    /// Under the search sheet the screen steps back. Not after a swipe to a new tab: that
    /// page has already slid away. Not with Reduce Motion either.
    private func recede() {
        guard Self.firstFrameShown, !LockWindow.isShown, pageShown, !swipedToNewTab, !reduceMotion else { return }
        ScreenRecess.begin()
    }

    private func unrecede() { ScreenRecess.end() }

    /// The search sheet, or in start-page mode a tab of its own in the deck's workspace. From the deck
    /// it grows out of the front card's place, where its card goes; from a page it slides in.
    private func startNewTab() {
        guard newTabStyle == .page else {
            search = .newTab(space: browser.space)
            return
        }
        // Already the overview to the user: a tab sliding in over a closing page kept the overview's bar.
        if pageShown, progress == 1, !lifting, !opening {
            transitionID += 1
            pageShown = false
            endTransition()
        }
        guard !pageShown else { return slideInNewTab() }
        let front = currentCard
        browser.open(nil)
        heldCard = front
        openPage()
    }

    /// From the right, as a swipe past the last tab brings one in: shown at once, it read as a cut.
    private func slideInNewTab() {
        guard !reduceMotion else {
            browser.open(nil)
            return showPageAtOnce()
        }
        land()
        transitionID += 1
        beginTransition()
        // A real tab, so its bar opens as it lands like a swiped-to one's; a stand-in's stayed short, then jumped.
        let tab = browser.appendBlank(in: browser.space)
        incomingTab = tab
        slideHome(tab, to: -(page.width + Self.swipeGap))
    }

    /// To an open tab picked on a start page or in search, as a bar swipe brings one: swapped at once, it read
    /// as a cut. From the right unless it comes earlier in the bar.
    private func slide(to tab: BrowserTab, leaving blank: BrowserTab?) {
        // Picked up to 0.3 s ago: it may have closed since.
        guard browser.tabs.contains(where: { $0 === tab }) else { return }
        guard pageShown, !swipedToNewTab, !reduceMotion, tab.id != browser.selectedID else {
            browser.select(tab)
            browser.dropBlank(blank)
            return showPageAtOnce()
        }
        land()
        transitionID += 1
        beginTransition()
        let order = browser.tabs(in: browser.selected.spaceID)
        let earlier = (order.firstIndex { $0 === tab } ?? .max) < (order.firstIndex { $0.id == browser.selectedID } ?? .max)
        incomingTab = tab
        onLanding = { browser.dropBlank(blank) }
        slideHome(tab, to: (earlier ? 1 : -1) * (page.width + Self.swipeGap))
    }

    /// Goes to the tab picked on a start page or in search. Picked in the search sheet, it grows out of its tile over
    /// the sheet: the sheet leaving first, the page grew out of where it had been.
    private func takeTabSwitch() {
        guard let request = browser.tabSwitch else { return }
        browser.tabSwitch = nil
        let tab = request.tab
        if search != nil, searchLayout == .sheet {
            if let tile = request.from, !tile.isEmpty, let image = tab.snapshot, !reduceMotion,
               tab.id != browser.selectedID, browser.tabs.contains(where: { $0 === tab }) {
                return TileZoom.run(image, from: tile) {
                    ScreenRecess.dropNow()
                    search = nil
                    guard browser.tabs.contains(where: { $0 === tab }) else { return }
                    land()
                    browser.select(tab)
                    browser.dropBlank(request.blank)
                    showPageAtOnce()
                    // Its picture stays over the page until it paints, as after a grow from a card.
                    reveal(tab, showing: image)
                } shown: {
                    guard browser.selected === tab, let page = tab.existingWebView else { return true }
                    return page.window != nil && !page.isHidden
                }
            }
            search = nil
            // No picture to grow (or Reduce Motion): from the sheet a grow came out of where it had been.
            return ScreenRecess.afterEnd { slide(to: tab, leaving: request.blank) }
        }
        ScreenRecess.afterEnd {
            if let tile = request.from, !tile.isEmpty {
                grow(to: tab, leaving: request.blank, from: tile)
            } else {
                slide(to: tab, leaving: request.blank)
            }
        }
    }

    /// To an open tab picked by its tile: it grows out of the tile over the page it leaves, as an app opens
    /// from its icon.
    private func grow(to tab: BrowserTab, leaving blank: BrowserTab?, from tile: CGRect) {
        guard pageShown, !swipedToNewTab, !reduceMotion, tab.id != browser.selectedID,
              browser.tabs.contains(where: { $0 === tab }) else { return slide(to: tab, leaving: blank) }
        land()
        beginTransition()
        pageBehind = (browser.selected, cover, coverView)
        browser.select(tab)
        browser.dropBlank(blank)
        openPage(from: tile)
    }

    /// Like Safari after a search: the page is already full screen under the search screen as it
    /// slides away, so neither the deck nor a grow-from-card shows in between.
    private func showPageAtOnce() {
        FrameMeter.mark("show page")
        transitionID += 1
        swipedToNewTab = false
        swipeX = 0
        // A swipe still landing would put its tab in front of this one.
        landing = nil
        arriving = false
        onLanding?()
        onLanding = nil
        if let incomingTab {
            self.incomingTab = nil
            browser.dropBlank(incomingTab)
        }
        endTransition()
        progress = 0
        pageShown = true
    }

    /// A Zen workspace is cleared once its page has shrunk onto its card: cleared first, the page had no card to land on.
    private func closeAllFromPage() {
        guard let space = browser.selected.spaceID, browser.zenSpaceIDs.contains(space) else {
            return browser.closeAll(in: browser.selected.spaceID)
        }
        closePage()
        clearingSpace = space
    }

    private func closePage() {
        FrameMeter.mark("close page")
        LeavingMenu.hide(atOnce: true)
        let landed = landing != nil || opening
        returns += 1
        land()
        beginTransition()
        transitionID += 1
        let id = transitionID
        let a = anchor ?? CGPoint(x: page.midX, y: page.midY)
        // Closed mid-grow, the page lands on the new tab's card, not back in the tile.
        if growingFromTile {
            heldCard = nil
            growingFromTile = false
        }
        Task {
            // The deck first centres on a tab just landed, or takes back a card pulled down to open it.
            if landed { await Task.yield() }
            withAnimation(cardMorph) {
                anchor = a
                progress = 1
                follow = followOntoCard(anchor: a)
            } completion: {
                guard id == transitionID else { return }
                pageShown = false
                endTransition()
                if let space = clearingSpace {
                    clearingSpace = nil
                    withAnimation(.smooth(duration: 0.35)) { browser.closeAll(in: space) }
                }
            }
        }
    }

    private static func fallbackCard(in page: CGRect) -> CGRect {
        let width = page.width * 0.72
        return CGRect(x: page.minX + (page.width - width) / 2, y: page.minY + page.height * 0.15,
                      width: width, height: width * 1.9)
    }

    // MARK: - Swipe between tabs

    /// The tab a bar swipe reveals, from the same workspace: dragging right shows the previous one,
    /// left the next one.
    private var swipeNeighbour: BrowserTab? {
        if let incomingTab { return incomingTab }
        let siblings = browser.tabs(in: browser.selected.spaceID)
        guard let index = siblings.firstIndex(where: { $0.id == browser.selectedID }) else { return nil }
        let next = swipeX > 0 ? index - 1 : index + 1
        return siblings.indices.contains(next) ? siblings[next] : nil
    }

    /// Like Safari: dragging left from the last tab of a workspace brings in a new one.
    private var swipeOpensNewTab: Bool {
        swipeX < 0 && swipeNeighbour == nil && browser.selected.url != nil
    }

    /// Puts the tab a committed swipe is sliding in in front, at once.
    private func land() {
        guard let landing else { return }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            browser.selectedID = landing.id
            cover = landing.snapshot
            coverView = nil
            awaitsPaint = landing.id
            swipeX = 0
            arriving = false
            incomingTab = nil
        }
        self.landing = nil
        if let onLanding {
            self.onLanding = nil
            onLanding()
        }
    }

    private func swipe(_ dx: CGFloat) {
        // A swipe during the last one's landing starts from the tab it was landing on.
        land()
        // A new swipe, possibly while the last one's page is still being revealed.
        if swipeX == 0 { transitionID += 1 }
        beginTransition()
        swipeX = dx
        // Resist past the first tab; past the last one waits a new tab.
        if swipeNeighbour == nil, !swipeOpensNewTab { swipeX = dx / 4 }
    }

    private func endSwipe(_ dx: CGFloat, predicted: CGFloat) {
        FrameMeter.mark("swipe end")
        let width = page.width + Self.swipeGap
        // Predicted includes the drag so far: opposite signs mean a flick back the other way.
        let committed = dx * predicted > 0 && (abs(dx) > width * 0.35 || abs(predicted) > width * 0.6)
        if swipeOpensNewTab, committed {
            FrameMeter.mark("swipe to new tab")
            swipeCommits += 1
            guard newTabStyle == .sheet else {
                // A real tab from here on, as + makes: the placeholder's bar stayed short, then jumped wide.
                let tab = browser.appendBlank(in: browser.selected.spaceID)
                incomingTab = tab
                slideHome(tab, to: -width)
                return
            }
            swipedToNewTab = true
            withAnimation(swipeCommit) { swipeX = -width }
            search = .newTab(space: browser.space)
            return
        }
        let id = transitionID
        guard let neighbour = swipeNeighbour, committed else {
            withAnimation(settle) { swipeX = 0 } completion: { if id == transitionID { settleBack() } }
            return
        }
        swipeCommits += 1
        slideHome(neighbour, to: swipeX > 0 ? width : -width)
    }

    /// Carries `neighbour` the rest of the way in and puts it in front.
    private func slideHome(_ neighbour: BrowserTab, to target: CGFloat) {
        let id = transitionID
        landing = neighbour
        landingFrom = browser.selectedID
        withAnimation(swipeCommit) {
            swipeX = target
            arriving = true
        } completion: {
            // Another swipe already landed it and went on.
            guard landing?.id == neighbour.id else { return }
            land()
            Task {
                // The neighbour's web view needs a moment to paint after being shown.
                try? await Task.sleep(for: .milliseconds(150))
                if id == transitionID { reveal(neighbour, showing: cover ?? neighbour.snapshot) }
            }
        }
    }
}


/// Asks to save a login just used. On the page in front, tab or link sheet: from under a sheet it can't come up.
struct SavePasswordAlert: ViewModifier {
    let inFront: Bool
    @Environment(AccountService.self) private var account

    private var title: String {
        guard let prompt = PasswordAutofill.shared.savePrompt else { return "" }
        let host = PasswordStore.host(prompt.origin)
        return prompt.existing == nil ? String(localized: "Save password for \(host)?")
            : String(localized: "Update password for \(host)?")
    }

    func body(content: Content) -> some View {
        content.alert(title, isPresented: Binding(
            get: { inFront && PasswordAutofill.shared.savePrompt != nil },
            set: { if !$0, inFront { PasswordAutofill.shared.savePrompt = nil } }
        ), presenting: PasswordAutofill.shared.savePrompt) { prompt in
            Button(prompt.existing == nil ? "Save" : "Update") {
                Task {
                    await PasswordAutofill.shared.save(prompt)
                    await account.sync()
                }
            }
            Button("Not Now", role: .cancel) {}
        } message: { prompt in
            let site = prompt.username.isEmpty ? String(localized: "For this site.") : String(localized: "For \(prompt.username).")
            Text(account.isSignedIn ? site + " " + String(localized: "It syncs to Zen.") : site)
        }
    }
}

/// Where the overview's cards are. Observed, not view state: they move on every frame of a drag, and only a
/// transition draws by them.
@Observable @MainActor private final class CardFrames {
    var all: [BrowserTab.ID: CGRect] = [:]
}

extension EnvironmentValues {
    /// Wider than tall, from the root's own size: the size class read compact on a portrait iPhone.
    @Entry var isLandscape = false
    /// The page's bar sits at the top: a phone on its side, or an iPad either way.
    @Entry var isBarOnTop = false
    /// An iPad's full-width window: the bar is a toolbar across the top, as Safari's there.
    @Entry var isPadToolbar = false
    /// Sheets open as a centered form, an iPad's full-width window, not from the bottom: heights
    /// tuned for the bottom cut them short there. A big iPhone on its side is regular width too, so not that alone.
    @Entry var sheetsCentered = false
    /// A camera column beside the page, as on the iPhone Duo.
    @Entry var hasSideColumn = false
    /// The screen is wider than tall, the Duo's open one included, which keeps the upright layout.
    @Entry var isWideScreen = false
}

/// How far a page pulled down from its top is moved: while the finger is on it, then as it settles.
@MainActor private func pullDrop(_ tab: BrowserTab, settle: PullSettle?) -> CGFloat {
    // Another tab selected mid-settle stays in place.
    tab.pull?.distance ?? tab.pullRelease?.distance ?? (settle?.tabID == tab.id ? settle?.drop : nil) ?? 0
}

/// A pull let go: its button pops, then the page springs back or flies off.
struct PullSettle: Equatable {
    /// Tells one pull's settle from the next, so a late one doesn't end a newer settle.
    let id = UUID()
    var tabID: UUID
    var action: BrowserTab.PullAction
    var drop: CGFloat
    /// The action has been taken; its button pops.
    var applied = false
}

/// A closed page's picture flying up off the screen while the next tab shows under it.
struct ClosingPage: Equatable {
    let id = UUID()
    var image: UIImage
    var drop: CGFloat
}

/// Moves the whole page down while it is pulled, fixed headers too, which a bounce leaves in place.
/// Its own modifier, so only it updates every frame of a pull.
private struct PullDropModifier: ViewModifier {
    let tab: BrowserTab
    let settle: PullSettle?

    func body(content: Content) -> some View {
        let drop = pullDrop(tab, settle: settle)
        content.modifier(FlyUp(drop: drop))
            // A pull called off springs back; the finger drives every other change.
            .animation(.snappy(duration: 0.3), value: tab.pull == nil)
    }
}

/// Down while pulled; closing, upward, shrinking and fading as a card swiped up in the deck does.
private struct FlyUp: ViewModifier {
    let drop: CGFloat

    func body(content: Content) -> some View {
        let up = min(0, drop)
        // Fades over most of a page's height, so the page is seen leaving; a deck card's 320 pt was a blink.
        content.scaleEffect(1 + up / 1800).opacity(1 + up / 900).offset(y: drop)
    }
}

/// The strip a pulled page opens above itself, in the page's top colour.
private struct PullGapView: View {
    let tab: BrowserTab
    let settle: PullSettle?

    var body: some View {
        tab.toolbarFill
            .frame(height: max(0, pullDrop(tab, settle: settle)))
            .animation(.snappy(duration: 0.3), value: tab.pull == nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
    }
}

/// A row of actions revealed above a page pulled down from its top, as Mail reveals its search field.
/// Drawn by hand: the system refresh control offers only one action.
private struct PullActionsView: View {
    let tab: BrowserTab
    let settle: PullSettle?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var pickSpace

    var body: some View {
        let drop = max(0, pullDrop(tab, settle: settle))
        let progress = min(1, max(0, drop / BrowserTab.pullThreshold))
        let pick = tab.pull?.pick ?? tab.pullRelease?.action ?? (settle?.tabID == tab.id ? settle?.action : nil)
        // Past the threshold, letting go acts; once let go, it has.
        row(pick: pick, armed: tab.pull?.armed ?? (pick != nil))
        .scaleEffect(0.8 + 0.2 * progress)
        .opacity(min(1, max(0, (progress - 0.25) / 0.6)))
        // Centred in the strip and cut by it, so the row comes out from under the page.
        .frame(maxWidth: .infinity)
        .frame(height: drop)
        .clipped()
        .environment(\.colorScheme, tab.toolbarScheme ?? colorScheme)
        .animation(.snappy(duration: 0.3), value: tab.pull == nil)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .haptic(.selection, trigger: tab.pull?.pick) { old, new in old != nil && new != nil }
        // As the system pull to refresh does at its trigger point.
        .haptic(.impact(weight: .medium), trigger: tab.pull?.armed ?? false) { old, new in !old && new }
        .allowsHitTesting(false)
        .accessibilityHidden(drop <= 0)
    }

    private func row(pick: BrowserTab.PullAction?, armed: Bool) -> some View {
        HStack(spacing: 28) {
            segment(.newTab, pick: pick, armed: armed, symbol: "plus", name: "New Tab")
            segment(.reload, pick: pick, armed: armed, symbol: "arrow.clockwise", name: "Reload")
            // A Zen folder's tab only unloads, as in the tabs menu.
            segment(.close, pick: pick, armed: armed, symbol: tab.fromZenFolder ? "moon.zzz" : "xmark",
                    name: tab.fromZenFolder ? "Unload Tab" : "Close Tab")
        }
        .animation(reduceMotion ? nil : .snappy, value: pick)
        .animation(.snappy(duration: 0.2), value: armed)
    }


    private func segment(_ action: BrowserTab.PullAction, pick: BrowserTab.PullAction?, armed: Bool,
                         symbol: String, name: LocalizedStringKey) -> some View {
        let picked = pick == action
        let applied = picked && settle?.tabID == tab.id && settle?.applied == true
        return Image(systemName: symbol)
            .font(.system(size: 19, weight: picked ? .semibold : .regular))
            .symbolEffect(.rotate.clockwise.byLayer, options: .nonRepeating, value: action == .reload && applied)
            .foregroundStyle(picked ? .primary : .secondary)
            .frame(width: 64, height: 40)
            .background {
                // A glass drop, as under a picker's selected segment, only while letting go would act.
                if picked && armed {
                    Color.clear.glassEffect(.regular, in: .capsule)
                        .matchedGeometryEffect(id: "pick", in: pickSpace)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            // Pops when let go, so the choice reads as taken.
            .scaleEffect(applied ? 1.2 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.5), value: applied)
            .accessibilityLabel(name)
            .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

/// One tab in the landscape strip; the selected one carries its close button, as in Safari.
private struct TabChip: View {
    let tab: BrowserTab
    let selected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    /// Shares out the strip's width when every tab fits, title centred, as in Safari.
    var stretch = false
    /// One selection capsule for the strip, so it slides from chip to chip.
    let selection: Namespace.ID

    var body: some View {
        HStack(spacing: 6) {
            if selected {
                Button("Close Tab", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            SiteIcon(host: tab.url?.host(), size: 16, fetch: !tab.isPrivate)
            Text(tab.title.isEmpty ? tab.url?.host() ?? String(localized: "New Tab") : tab.title)
                .lineLimit(1)
        }
        .font(.footnote.weight(selected ? .semibold : .regular))
        .padding(.horizontal, 10)
        .frame(minWidth: 170, idealWidth: 170, maxWidth: stretch ? .infinity : 170, minHeight: 28, maxHeight: 28,
               alignment: stretch ? .center : .leading)
        .background {
            // Per layout: ViewThatFits builds both rows, and one id in both would have two sources.
            if selected { Capsule().fill(.primary.opacity(0.12)).matchedGeometryEffect(id: stretch, in: selection) }
        }
        .contentShape(.capsule)
        .onTapGesture(perform: onSelect)
    }
}

/// A tab's page growing out of a tile in the search sheet, over the sheet, as an app opens from Spotlight. On the
/// window in UIKit: SwiftUI's page lies under the sheet.
@MainActor
private enum TileZoom {
    /// The picture and the touch shield, lifted once the sheet has gone: until then the page under it still showed
    /// the old tab, which came through the fade.
    private static var lift: (() -> Void)?

    /// Its picture covers the window, and a closing sheet with it.
    static var isCovering: Bool { lift != nil }

    static func sheetGone() {
        let action = lift
        lift = nil
        action?()
    }

    /// `shown` says when the tab's web view is on screen; WebKit then takes a few frames to draw it.
    static func run(_ image: UIImage, from tile: CGRect, covered: @escaping () -> Void, shown: @escaping () -> Bool) {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return covered() }
        // The keyboard's own window lies over this one: it goes down as the page grows.
        window.endEditing(true)
        // Over the whole window, so the sheet left under it takes no second tap.
        let shield = UIView(frame: window.bounds)
        window.addSubview(shield)
        let box = UIView(frame: tile)
        box.clipsToBounds = true
        box.backgroundColor = .black
        box.layer.cornerCurve = .continuous
        box.layer.cornerRadius = 14
        let picture = UIImageView(image: image)
        picture.frame = fill(box.bounds.size, with: image.size)
        box.addSubview(picture)
        window.addSubview(box)
        UIView.animate(springDuration: 0.45, bounce: 0) {
            box.frame = window.bounds
            box.layer.cornerRadius = 0
            picture.frame = fill(window.bounds.size, with: image.size)
        }
        // Within a point of full screen by then; the completion came ~0.4 s later.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            // The sheet slid away under the fading page even with animations off: hidden, it leaves unseen.
            var top = window.rootViewController
            while let next = top?.presentedViewController { top = next }
            top?.presentationController?.containerView?.isHidden = true
            lift = {
                Task {
                    // A page shown again drew ~100 ms late on a phone, and the old one came through the fade.
                    for _ in 0..<60 where !shown() { try? await Task.sleep(for: .milliseconds(16)) }
                    try? await Task.sleep(for: .milliseconds(120))
                    UIView.animate(withDuration: 0.2) { box.alpha = 0 } completion: { _ in
                        box.removeFromSuperview()
                        shield.removeFromSuperview()
                    }
                }
            }
            covered()
            // A sheet that never reports going still lets the page through.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { sheetGone() }
        }
    }

    /// Covers `size`, cropped from the top-left as a card's picture is.
    private static func fill(_ size: CGSize, with image: CGSize) -> CGRect {
        let scale = max(size.width / max(image.width, 1), size.height / max(image.height, 1))
        return CGRect(x: 0, y: 0, width: image.width * scale, height: image.height * scale)
    }
}

/// The screen stepping back behind the search sheet, as a snapshot scaled in UIKit. Its Core Animation
/// spring keeps running while the main thread builds the sheet; a SwiftUI animation dropped frames there.
@MainActor
private enum ScreenRecess {
    private static weak var cover: UIView?
    /// The cover easing back after the sheet, until it is removed.
    private static weak var leaving: UIView?
    private static var whenGone: [() -> Void] = []

    /// Runs `action` once the page is back in place: a slide under the cover ended before it showed.
    static func afterEnd(_ action: @escaping () -> Void) {
        guard cover != nil || leaving != nil else { return action() }
        whenGone.append(action)
    }

    private static func gone() {
        let actions = whenGone
        whenGone = []
        actions.forEach { $0() }
    }

    static func begin() {
        guard cover == nil,
              let root = UIApplication.shared.connectedScenes
                  .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController?.view,
              let snapshot = root.snapshotView(afterScreenUpdates: false) else { return }
        // In the root view, so under the sheet's own container.
        let cover = UIView(frame: root.bounds)
        cover.backgroundColor = .black
        cover.isUserInteractionEnabled = false
        snapshot.frame = cover.bounds
        snapshot.clipsToBounds = true
        snapshot.layer.cornerCurve = .continuous
        cover.addSubview(snapshot)
        root.addSubview(cover)
        self.cover = cover
        // Scaled about the bottom edge; matched to a reference recording.
        let scale = 0.92
        UIView.animate(springDuration: 0.45, bounce: 0) {
            snapshot.transform = CGAffineTransform(translationX: 0, y: cover.bounds.height * (1 - scale) / 2)
                .scaledBy(x: scale, y: scale)
            snapshot.layer.cornerRadius = 40
        }
    }

    /// During a swipe down: the page follows the sheet, and goes back if the swipe is called off.
    static func end(alongside coordinator: any UIViewControllerTransitionCoordinator) {
        guard let cover, let snapshot = cover.subviews.first else { return }
        let transform = snapshot.transform
        let radius = snapshot.layer.cornerRadius
        coordinator.animateAlongsideTransition(in: cover, animation: { _ in
            snapshot.transform = .identity
            snapshot.layer.cornerRadius = 0
        }) { context in
            if context.isCancelled {
                snapshot.transform = transform
                snapshot.layer.cornerRadius = radius
            } else {
                if self.cover === cover { self.cover = nil }
                // As in `end()`, but a slide waiting for the page must not run under the cover.
                if whenGone.isEmpty {
                    UIView.animate(withDuration: 0.2) { cover.alpha = 0 } completion: { _ in cover.removeFromSuperview() }
                } else {
                    cover.removeFromSuperview()
                }
                gone()
            }
        }
    }

    /// At once: a page grown over the sheet already covers the screen.
    static func dropNow() {
        cover?.removeFromSuperview()
        cover = nil
        gone()
    }

    static func end() {
        guard let cover, let snapshot = cover.subviews.first else { return }
        self.cover = nil
        leaving = cover
        UIView.animate(springDuration: 0.45, bounce: 0) {
            snapshot.transform = .identity
            snapshot.layer.cornerRadius = 0
        } completion: { _ in
            cover.removeFromSuperview()
            gone()
        }
        // The page may have changed under its picture, as one reloading after a launch does.
        UIView.animate(withDuration: 0.2, delay: 0.2) { cover.alpha = 0 }
        // Within a point of its place by 0.3 s: a slide waiting for the completion stood still first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard !whenGone.isEmpty, leaving === cover, self.cover == nil else { return }
            cover.removeFromSuperview()
            gone()
        }
    }
}

/// Calls `action` when the sheet it sits in starts to go, or moves the page with a swipe that may be
/// called off. SwiftUI clears the sheet's binding only once the sheet has gone.
private struct SheetLeaving: UIViewControllerRepresentable {
    let action: () -> Void

    func makeUIViewController(context: Context) -> Watcher { Watcher(action: action) }
    func updateUIViewController(_ watcher: Watcher, context: Context) { watcher.action = action }

    final class Watcher: UIViewController {
        var action: () -> Void

        init(action: @escaping () -> Void) {
            self.action = action
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let coordinator = transitionCoordinator, coordinator.isInteractive else { return action() }
            ScreenRecess.end(alongside: coordinator)
        }
    }
}

/// For a few seconds after a tab closes, a capsule offers to put it back.
private struct UndoCloseCapsule: View {
    @Environment(BrowserModel.self) private var browser
    @State private var restores = 0

    var body: some View {
        ZStack {
            if let undo = browser.undo {
                Button("Undo Close Tab", systemImage: "arrow.uturn.backward") {
                    restores += 1
                    withAnimation(.smooth(duration: 0.35)) { browser.undoClose() }
                }
                .font(.subheadline.weight(.medium))
                .buttonStyle(.glass)
                // Regular, not large: large stood taller than the switcher's pill below it.
                .controlSize(.regular)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: undo.tab.id) {
                    guard (try? await Task.sleep(for: .seconds(3))) != nil else { return }
                    browser.dropUndo()
                }
            } else if let unloaded = browser.unloaded {
                Label(unloaded.folder.map { String(localized: "Unloaded, still in \($0)") } ?? String(localized: "Unloaded, still in its folder"),
                      systemImage: "moon.zzz")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: unloaded.id) {
                        guard (try? await Task.sleep(for: .seconds(2.5))) != nil else { return }
                        if browser.unloaded?.id == unloaded.id { browser.unloaded = nil }
                    }
            }
        }
        .animation(.snappy, value: browser.undo?.tab.id)
        .animation(.snappy, value: browser.unloaded)
        .haptic(.impact(weight: .light), trigger: browser.undo?.tab.id) { _, new in new != nil }
        .haptic(.success, trigger: restores)
    }
}

/// Watches a page's scroll offset in a view of its own. Read in PageView's body, the offset re-ran all
/// of it, bar and sheets included, on every scroll frame.
private struct ScrollWatch: View {
    let tab: BrowserTab
    let onChange: (CGFloat, CGFloat) -> Void

    var body: some View {
        Color.clear.onChange(of: tab.scrollY) { onChange($0, $1) }
    }
}

/// How far a page is on its way to its card. Observed, not view state: as state each step of a finger rebuilt the
/// whole screen, bar and glass included.
@Observable @MainActor private final class PageRise {
    /// 0 full size, 1 the size of its card.
    var progress: CGFloat = 0 {
        didSet {
            if started != (progress > 0) { started = progress > 0 }
            if passedCommit != (progress > commit) { passedCommit = progress > commit }
        }
    }
    var follow: CGSize = .zero
    var anchor: CGPoint?
    private(set) var started = false
    /// Letting go now opens the overview.
    private(set) var passedCommit = false
    @ObservationIgnored var commit: CGFloat = 1
}

/// Reads observed values in a body of its own, so a change rebuilds only what is inside.
private struct Observing<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

/// Tells one evaluation of a body from the next.
private final class Made: Sendable {}

/// Hands its content an animated progress, so a spring between two values still passes through every
/// layout in between instead of interpolating the end frames.
private struct Morphing<Content: View>: View, Animatable {
    var progress: CGFloat
    var shrink: CGFloat
    var arrive: CGFloat
    var lift: CGFloat
    /// From the body that captured `content`, so a new one is never taken for the old.
    let made: Made
    @ViewBuilder let content: (CGFloat, CGFloat, CGFloat, CGFloat) -> Content

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(progress, lift), AnimatablePair(shrink, arrive)) }
        set {
            (progress, lift) = (newValue.first.first, newValue.first.second)
            (shrink, arrive) = (newValue.second.first, newValue.second.second)
        }
    }

    var body: some View {
        Held(values: [progress, shrink, arrive, min(lift, PageView.barReach)], made: made, content: content).equatable()
    }

    /// The bar and its glass, left alone while nothing in it moves: rebuilt on every step, it was the dearest part of a lift.
    private struct Held: View, Equatable {
        let values: [CGFloat]
        let made: Made
        let content: (CGFloat, CGFloat, CGFloat, CGFloat) -> Content

        var body: some View { content(values[0], values[1], values[2], values[3]) }

        nonisolated static func == (a: Self, b: Self) -> Bool { a.made === b.made && a.values == b.values }
    }
}

/// A measurement and the tab it belongs to, so a reused view reports it again for another tab.
private struct TabValue<Value: Equatable>: Equatable {
    let tab: BrowserTab.ID
    let value: Value
}

/// The tabs button's face, the count in a rounded square; the search field's Cancel turns into it too.
struct TabCountGlyph: View {
    let count: Int

    var body: some View {
        // The square keeps its size at any text size, so the number stops growing at the default and shrinks to fit.
        Text(count > 99 ? "99+" : "\(count)")
            .font(.footnote.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.large)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 2)
            .frame(width: 22, height: 22)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineWidth: 1.5))
    }
}

private extension View {
    /// Bar controls the search field in the bar lacks: they fade in after it lands, not in its last frame.
    func shownAfterSearch(_ searching: Bool) -> some View {
        animation(.easeOut(duration: 0.25)) { $0.modifier(FrameFade(shown: searching ? 0 : 1)) }
    }
}

/// Fades and grows in frame by frame: inside the bar's glass container a plain opacity animation drew only
/// its last frame.
private struct FrameFade: ViewModifier, Animatable {
    var shown: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var animatableData: CGFloat {
        get { shown }
        set { shown = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(shown).scaleEffect(reduceMotion ? 1 : 0.8 + 0.2 * shown)
    }
}

/// A button beside the capsule as the bar collapses: gone by halfway, shrinking slightly where it is.
private struct FadeInPlace: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(1 - 0.25 * progress)
            .opacity(max(0, 1 - progress * 2))
    }
}

/// The system zoom transition out of `id`, or the standard sheet when there is none or with Reduce Motion.
private struct ZoomFromSource: ViewModifier {
    let id: String?
    let namespace: Namespace.ID
    @Environment(BrowserModel.self) private var browser
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let id, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
                .background(ZoomSheetDrag(browser: browser))
        } else {
            content
        }
    }

    /// Ends a closing sheet's morph on screen: UIKit runs it about a second more, drawing a copy of the
    /// source cut to its old bounds, over the bar or the deck.
    static func landLeavingSheet(in browser: BrowserModel) {
        guard !TileZoom.isCovering, let root = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController,
              let window = root.view.window else { return }
        var controller = root
        while let next = controller.presentedViewController, !next.isBeingDismissed { controller = next }
        guard let leaving = controller.presentedViewController, let coordinator = leaving.transitionCoordinator
        else { return }
        // Whatever holds the app's own view stays: the rest is that transition's.
        let layers = window.subviews.filter { !root.view.isDescendant(of: $0) && !controller.view.isDescendant(of: $0) }
        guard layers.contains(where: { !$0.isHidden }) else { return }
        // At once: the glass morph ignores an animated alpha, and the bar it replaces is gone within two frames.
        layers.forEach { $0.isHidden = true }
        browser.sheetSourceCopy += 1
        coordinator.animate(alongsideTransition: nil) { _ in layers.forEach { $0.isHidden = false } }
    }
}

/// Gives a finger on a zoomed sheet the standard sheet drag. The zoom's own drag closed a half-height
/// sheet at once and shrank a tall one with its bottom cut square.
private struct ZoomSheetDrag: UIViewControllerRepresentable {
    let browser: BrowserModel

    func makeUIViewController(context: Context) -> Controller { Controller(browser: browser) }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private let browser: BrowserModel
        private var touch: SheetTouch?
        /// The zoom, taken off the sheet while a finger is on it.
        private var zoom: UIViewController.Transition?
        private var start = CGPoint.zero
        private var dragged = false

        init(browser: BrowserModel) {
            self.browser = browser
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        private var sheet: UIViewController {
            var root: UIViewController = self
            while let parent = root.parent { root = parent }
            return root
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard touch == nil, let view = sheet.presentationController?.presentedView else { return }
            let touch = SheetTouch(target: self, action: #selector(touched))
            touch.cancelsTouchesInView = false
            touch.delaysTouchesEnded = false
            touch.delegate = self
            view.addGestureRecognizer(touch)
            self.touch = touch
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard sheet.isBeingDismissed, let coordinator = sheet.transitionCoordinator else { return }
            if zoom != nil {
                // Sliding away, the sheet uncovers the bar.
                browser.sheetSourceCopy += 1
                coordinator.animate(alongsideTransition: nil) { [weak self] context in
                    if context.isCancelled { self?.restoreZoom() }
                }
            } else {
                // On the window: the sheet no longer takes touches.
                let finger = SheetTouch()
                finger.cancelsTouchesInView = false
                finger.delaysTouchesEnded = false
                finger.delegate = self
                view.window?.addGestureRecognizer(finger)
                Task {
                    // The morph looks landed by then; only its tail is left.
                    try? await Task.sleep(for: .seconds(0.45))
                    // A new capsule would drop a press on the old one. A bar swipe lands the sheet itself.
                    while finger.state == .began || finger.state == .changed {
                        try? await Task.sleep(for: .milliseconds(50))
                    }
                    finger.view?.removeGestureRecognizer(finger)
                    ZoomFromSource.landLeavingSheet(in: self.browser)
                }
            }
        }

        /// Already going, or on its way back from a drag: the transition's end decides.
        private func settle() {
            if !sheet.isBeingDismissed { restoreZoom() }
        }

        private func restoreZoom() {
            guard let zoom else { return }
            sheet.preferredTransition = zoom
            self.zoom = nil
        }

        @objc private func touched(_ touch: SheetTouch) {
            let point = touch.location(in: nil)
            switch touch.state {
            case .began, .changed:
                if touch.state == .began { start = point; dragged = false }
                if hypot(point.x - start.x, point.y - start.y) > 10 { dragged = true }
                // On every move: SwiftUI sets the zoom again when it updates the sheet.
                guard let zoom = sheet.preferredTransition else { return }
                self.zoom = zoom
                sheet.preferredTransition = nil
            case .ended, .cancelled:
                // A tap may close the sheet, and that keeps the zoom. A drag's own end comes after this one.
                if dragged { DispatchQueue.main.async { self.settle() } } else { settle() }
            default: break
            }
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// Marks the view a sheet grows out of; only the selected tab's bar, not a swipe neighbour's.
struct SheetSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    var enabled = true
    @Environment(BrowserModel.self) private var browser

    func body(content: Content) -> some View {
        // Always applied, under another id when off: a branch rebuilt the capsule, glass and all, as a
        // neighbour became current.
        content.matchedTransitionSource(id: enabled ? id : "\(id).off", in: namespace)
            .id(browser.sheetSourceCopy)
    }
}

/// Masks content right of a global x, wherever the content itself has moved.
private struct ClipBefore: ViewModifier {
    let x: CGFloat

    func body(content: Content) -> some View {
        content.mask(alignment: .leading) {
            GeometryReader { geo in
                Rectangle().frame(width: max(0, x - geo.frame(in: .global).minX))
            }
        }
    }
}

/// What a swipe past the last tab brings in.
private struct NewTabPlaceholder: View {
    let spaceID: String?
    @AppStorage(SettingsKey.newTabStyle) private var style = NewTabStyle.sheet

    var body: some View {
        if style == .page {
            BlankTab(spaceID: spaceID)
        } else {
            Color(.systemBackground).overlay {
                Label("New Tab", systemImage: "plus")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PageVeil {
    let id = UUID()
    let image: UIImage?
    let host: String?
    var fading = false
}

/// A full-screen page snapshot, top-aligned; the site's icon on the theme's background when there is none yet.
private struct PageImage: View {
    let image: UIImage?
    var view: UIView? = nil
    let host: String?
    /// A tab without a page, which has no snapshot: drawn itself, not a blank web page's white.
    var blank = false
    var space: String? = nil
    var offset: CGFloat = 0
    /// Its failure screen is drawn over the web view, so no snapshot of the page has it.
    var failed: BrowserTab? = nil
    /// The web view's place in the page and what fills beside it, as live: otherwise it landed with white
    /// stripes and a sideways jump.
    var sides = EdgeInsets()
    var sideFill = Color.white
    /// 0 laid out as the live page, 1 as its card, which starts at the web view's edge; moved between
    /// them, or it jumped at one end.
    var progress: CGFloat = 0
    var blankDrop: CGFloat = 0
    /// Raises the icon into the part of the page a card shows: centred, it started below a tile's square crop.
    var iconLift: CGFloat = 0

    var body: some View {
        sideFill.overlay(alignment: .top) {
            if blank, image == nil {
                Color(.systemGroupedBackground).overlay(alignment: .top) {
                    BlankTab(spaceID: space, offset: offset).offset(y: blankDrop * (1 - progress))
                }
                .overlay(alignment: .top) { snapshotView }
            } else {
                // Under a picture, the white of a page; under the site's icon while it loads, the theme's own.
                (image == nil && view == nil ? Color(.systemBackground) : Color.white).overlay(alignment: .top) {
                    if let image { Image(uiImage: image).resizable().scaledToFit() }
                }
                .overlay {
                    if image == nil, view == nil { SiteIcon(host: host, size: 56).offset(y: -iconLift) }
                }
                .overlay(alignment: .top) { snapshotView }
                .padding(.leading, sides.leading)
                .padding(.trailing, sides.trailing)
                .offset(x: -sides.leading * progress)
            }
        }
        .overlay {
            if let failed, failed.loadFailure != nil { LoadFailurePage(tab: failed) }
        }
    }

    /// The live snapshot over the saved image: it draws a few frames late, and white showed meanwhile.
    @ViewBuilder private var snapshotView: some View {
        if let view { SnapshotHost(view: view) }
    }
}

extension BrowserTab {
    /// Beside the page in side safe areas, its own colour, as Safari: a fixed grey read as black bars beside
    /// dark pages.
    var sideFill: Color {
        if loadFailure != nil { return Color(.systemBackground) }
        if url != nil, let color = pageBackground { return Color(uiColor: color) }
        return Color(.systemGroupedBackground)
    }

    /// For pictures of the page in transitions: before its first paint WebKit reports default white, which flashed
    /// over the deck as a page grew.
    var drawnSideFill: Color { hasPainted || loadFailure != nil ? sideFill : Color(.systemGroupedBackground) }

    /// Behind the iPad's top bar and the link sheet's header: the theme-color, else what is beside the page.
    var toolbarColor: UIColor? {
        guard hasPainted, loadFailure == nil, url != nil else { return nil }
        return pageThemeColor ?? pageBackground
    }

    var toolbarFill: Color { toolbarColor.map(Color.init(uiColor:)) ?? drawnSideFill }

    /// The bar follows its fill: left to adapt, its glass stayed light over a dark one after the deck.
    var toolbarScheme: ColorScheme? {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard let toolbarColor, toolbarColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5 ? .dark : .light
    }
}

/// In place of a page that couldn't load; WebKit shows no error page of its own.
private struct LoadFailurePage: View {
    let tab: BrowserTab

    var body: some View {
        ContentUnavailableView {
            Label("Can't Open This Page", systemImage: "exclamationmark.circle")
        } description: {
            Text(tab.loadFailure?.message ?? "")
        } actions: {
            Button("Try Again") { tab.retryFailedLoad() }
                .buttonStyle(.borderedProminent)
                .modifier(ProminentLabel())
            if tab.pageURL != nil { Button("Back to Page") { tab.dismissLoadFailure() } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

/// Shows a render-server snapshot view; SwiftUI scales and clips it like an image.
private struct SnapshotHost: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.clipsToBounds = true
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        guard view.superview !== container else { return }
        container.subviews.forEach { $0.removeFromSuperview() }
        view.frame.origin = .zero
        container.addSubview(view)
    }
}

/// Full screen at 0; at 1 a rounded crop from the top with the card's aspect.
private struct PageMask: Shape {
    var progress: CGFloat
    /// The swipe's rounding, animated with it.
    var minRadius: CGFloat
    /// The part of the page the card shows, in the page's own size.
    let crop: CGSize
    /// The card's size against the screen's; the page is drawn unscaled and shrunk afterwards.
    let scale: CGFloat

    /// The radius is worked out per frame from these: passed in whole, it held its end value for the
    /// whole animation, and a page opening from the deck kept square corners until it landed.
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, minRadius) }
        set { (progress, minRadius) = (newValue.first, newValue.second) }
    }

    /// The card's own corner: the deck's, or the grid's smaller one.
    let cardRadius: CGFloat
    /// The smallest screen corner of a Face ID iPhone, so at full size the corners hide behind the screen's.
    private static let screenRadius: CGFloat = 39

    func path(in rect: CGRect) -> Path {
        let width = rect.width + (crop.width - rect.width) * progress
        let height = rect.height + (crop.height - rect.height) * progress
        let onScreen = Self.screenRadius + (cardRadius - Self.screenRadius) * progress
        let radius = max(onScreen / (1 + (scale - 1) * progress), minRadius)
        return Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: width, height: height),
                    cornerRadius: radius, style: .continuous)
    }
}

/// The live page: every tab's web view in one host, the selected one shown, with the bar over it.
private struct PageView: View {
    /// The search screen, shown by the root over everything.
    @Binding var search: NewTabView.Mode?
    let searchLayout: NewTabView.Layout
    /// The layout as it is now, for the sheet's closures, which keep the one they were made with.
    @State private var liveLayout = NewTabView.Layout.sheet
    let sheetSource: Namespace.ID
    let liveHidden: Bool
    /// The page is in front, not hidden behind the deck.
    let inFront: Bool
    let sheetsDismissed: Int
    let rise: PageRise
    /// Growing over another page, not out of the overview.
    let fromTile: Bool
    private var chromeOpacity: Double { max(0, 1 - rise.progress * 2.5) }
    /// How far the page has shrunk toward its card, 0 to 1.
    private var lift: CGFloat { fromTile ? 0 : rise.progress }
    /// A finger holds the page up.
    let lifting: Bool
    /// The `lift` past which letting go opens the overview.
    let liftCommit: CGFloat
    let overviewBar: OverviewBar
    let swipeX: CGFloat
    let pageWidth: CGFloat
    let safeInsets: EdgeInsets
    let swipeNeighbour: BrowserTab?
    let swipeOpensNewTab: Bool
    let arriving: Bool
    let transitionLayer: AnyView
    /// Finger translation and global start point, live.
    let onLift: (CGSize, CGPoint) -> Void
    /// Final and predicted translation when the finger lifts.
    let onLiftEnd: (CGSize, CGSize) -> Void
    /// Sideways drag on the bar, live and on release (with predicted travel): switches tabs.
    let onSwipe: (CGFloat) -> Void
    let onSwipeEnd: (CGFloat, CGFloat) -> Void
    let onShowTabs: () -> Void
    let onCloseAll: () -> Void
    /// The search sheet opened or switched to a page.
    let onSearchOpen: () -> Void
    /// The search sheet started to go, before SwiftUI clears its binding.
    let onSearchLeave: () -> Void
    /// The start page's top inset as laid out live, for its copy in transitions.
    let onStartPageTop: (CGFloat) -> Void
    /// A new tab, as the new-tab style has it.
    let onNewTab: () -> Void

    @Environment(BrowserModel.self) private var browser
    @AppStorage(SettingsKey.collapseOnScroll) private var collapseOnScroll = true
    @AppStorage(SettingsKey.fullWidthPages) private var fullWidthPages = true
    @AppStorage(SettingsKey.cornerButton) private var cornerButton = CornerButton.tabs
    @AppStorage(SettingsKey.barActions) private var barActions = BarAction.encode(BarAction.defaults)
    @AppStorage(SettingsKey.translateTarget) private var translateTarget = ""
    @AppStorage(SettingsKey.searchEngine) private var engine = SearchEngine.duckDuckGo
    /// The clipboard holds text or a link. Checking asks nothing of the user; only the paste control reads it.
    @State private var canPaste = false
    /// Settled state: the page's insets and the landscape strip follow it, not the live progress.
    @State private var collapsed = false
    /// A pull let go, while its button pops and its page returns.
    @State private var pullSettle: PullSettle?
    @State private var closingPage: ClosingPage?
    /// How far a closing page flies up.
    @State private var pageHeight: CGFloat = 900
    /// 0 is the full bar, 1 the pill. Follows the scroll while it moves, then settles at either end.
    @State private var collapse: CGFloat = 0
    @State private var settleTimer = SettleTimer()
    /// The collapsed pill's width: its host label plus padding.
    @State private var pillWidth: CGFloat = 120
    /// The host label's centre in the full bar, relative to the capsule's centre.
    /// Per tab: its neighbour's capsule lands with the buttons of its own page, not the current tab's.
    @State private var hostOffsets: [BrowserTab.ID: CGFloat] = [:]
    /// The room between the bar's icons; a fixed allowance for all of them cut short addresses.
    @State private var hostSlots: [BrowserTab.ID: CGFloat] = [:]
    /// Each tab's host label width at full size, for its compact capsule during a swipe.
    @State private var labelWidths: [BrowserTab.ID: CGFloat] = [:]
    /// The tab whose scroll offset was seen last.
    @State private var scrollTab: BrowserTab.ID?
    /// The page's bottom inset follows the bar, and that nudges the scroll position; scroll changes
    /// right after a toggle are ignored so the bar doesn't flip back and forth.
    @State private var collapseToggled = Date.distantPast
    @State private var showSettings = false
    @State private var reader: ReaderArticle?
    @State private var showPageSheet = false
    @State private var intelligenceSearch: IntelligenceSearchRequest?
    /// When a long press opened the sheet; the tap that ends the same touch is ignored.
    @State private var longPressed = Date.distantPast
    private var justLongPressed: Bool { Date.now.timeIntervalSince(longPressed) < 0.8 }
    /// The page sheet's choice, run once the sheet has gone.
    @State private var pageAction: PageSheet.Action?
    @State private var showDownloads = false
    /// The tab whose address is showing "Reader Available" for a moment.
    @State private var readerAnnounced: BrowserTab.ID?
    /// A finished download whose bar button has gone.
    @State private var dismissedDownload: UUID?
    /// Set to start a translation; invalidated to run it again.
    @State private var translation: TranslationSession.Configuration?
    /// The tab whose page shows a translation, so its menu offers the original back.
    @State private var translationFailed = false
    @State private var translating = false
    @State private var alreadyTranslated = false
    /// The page's language when Apple's translator can't handle it, for the alert.
    @State private var unsupportedLanguage: String?
    @State private var sendResult: SendResult?
    /// The tab a new Zen folder is being named for.
    @State private var folderFor: BrowserTab?
    @State private var folderName = ""
    @Environment(AccountService.self) private var account

    private enum SendResult: Identifiable {
        case sent(String), failed
        var id: String { if case .sent(let name) = self { name } else { "failed" } }
    }
    @State private var readerUnavailable = false
    @State private var dragAxis: Axis?
    @Namespace private var stripSelection
    /// A sideways drag that started off the address field: tab switching belongs to the field only.
    @State private var dragIgnored = false
    /// The address field's global frame, expanded or collapsed.
    @State private var addressFrame: CGRect = .zero
    /// Where the buttons that stay put during a swipe begin; sliding capsules' content ends there.
    @State private var trailingButtonsMinX: CGFloat = .infinity
    /// True while the finger is down; resets on its own when the system cancels the drag.
    @GestureState private var dragging = false
    /// A phone on its side or an iPad: as in Safari, the bar is at the top with a strip of the tabs under it.
    @Environment(\.isBarOnTop) private var landscape
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isPadToolbar) private var padToolbar
    @Environment(\.isWideScreen) private var wideScreen
    private static let stripHeight: CGFloat = 36
    /// The strip lists the workspace's tabs; one tab needs no strip.
    private var showsStrip: Bool { browser.tabs(in: browser.selected.spaceID).count > 1 }
    /// Landscape: the top chrome's height under the safe area, the page's top inset. Collapsed, the pill.
    private var topChromeHeight: CGFloat {
        collapsed ? 44 : Self.barHeight + (showsStrip ? Self.stripHeight + 6 : 0)
    }

    /// The iPad band behind the bar, following the collapse as the pill does rather than snapping.
    private var padToolbarHeight: CGFloat {
        // The strip's share shrinks as it fades out, not when it is removed once settled.
        Self.barHeight - 12 * collapse + (showsStrip && !collapsed ? (Self.stripHeight + 6) * (1 - collapse) : 0)
    }

    /// The bar's height (48) plus its top padding (8); with the home indicator, the page's bottom inset.
    private static let barHeight: CGFloat = 56
    /// Collapsed, the pill drops into the home indicator area and the page gets the space back, as in
    /// Safari: measured there, the pill's bottom sits about 14 pt above the screen edge.
    private func collapseDrop(_ insets: EdgeInsets) -> CGFloat { max(0, insets.bottom - 7) }
    private static let collapsedInset: CGFloat = 50

    var body: some View {
        let tab = browser.selected
        let insets = safeInsets
        // Full-width pages run under the Duo's camera column; its buttons float over them.
        let trailing = sideRail && fullWidthPages ? 0 : insets.trailing
        ZStack(alignment: .bottom) {
                // Fills the side cutouts the page keeps clear of (the Duo's camera column, a notch side) with what
                // is under them, as Safari: a fixed grey read as black bars beside dark pages.
                if insets.leading > 0 || insets.trailing > 0 {
                    (liveHidden ? tab.drawnSideFill : tab.sideFill)
                    // Fades with the bar: it spans the screen and hid the deck behind a shrinking page.
                    .opacity(chromeOpacity)
                }
                // Shown in the gap between sliding pages during a swipe.
                if swipeX != 0 { Color(.systemGray5) }
                // Full screen like Safari, with the status bar and the bar declared obscured: fixed
                // headers sit below the status bar, fixed bottom menus above the bar, and content
                // scrolls under both. The bottom inset shrinks only while the bar is collapsed.
                if !liveHidden { PullGapView(tab: tab, settle: pullSettle) }
                // Swapped for its snapshot in one frame: caught in a drag's animation, the two cross-faded.
                WebHost(browser: browser, inFront: inFront, insets: pageInsets(insets), viewport: viewportInsets(insets))
                    // Clear of side cutouts, as Safari lays out: the iPhone Duo's camera column and the
                    // notch side in landscape. Top and bottom stay obscured insets, under which content scrolls.
                    .padding(.leading, insets.leading)
                    .padding(.trailing, trailing)
                    .modifier(PullDropModifier(tab: tab, settle: pullSettle))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
                    .opacity(liveHidden ? 0 : 1)
                    .animation(nil, value: liveHidden)
                if tab.url == nil, tab.openerID == nil {
                    BlankTab(spaceID: tab.spaceID, tab: tab,
                             insets: EdgeInsets(top: pageInsets(insets).top, leading: insets.leading,
                                                bottom: 0, trailing: trailing),
                             isCovered: liveHidden)
                        // Each blank tab its own page, so one's scroll position isn't another's.
                        .id(tab.id)
                        .opacity(liveHidden ? 0 : 1)
                        .animation(nil, value: liveHidden)
                }
                if tab.loadFailure != nil {
                    LoadFailurePage(tab: tab)
                        .opacity(liveHidden ? 0 : 1)
                        .animation(nil, value: liveHidden)
                }
                if !liveHidden {
                    PullActionsView(tab: tab, settle: pullSettle)
                        .padding(.top, pageInsets(insets).top)
                        .padding(.leading, insets.leading)
                        .padding(.trailing, trailing)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                // Pinned to the page's corner: centred, it sat half the camera column to the right.
                transitionLayer
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                // Above the page, which the close hides while the next tab takes its place.
                if let closingPage {
                    Image(uiImage: closingPage.image).resizable()
                        .modifier(FlyUp(drop: closingPage.drop))
                        .padding(.leading, insets.leading)
                        .padding(.trailing, trailing)
                        .allowsHitTesting(false)
                }
                if landscape {
                    if padToolbar {
                        // A toolbar in the page's colour, as Safari's on iPad: content scrolled under the bar showed through.
                        tab.toolbarFill
                            .frame(height: insets.top + padToolbarHeight)
                            .frame(maxHeight: .infinity, alignment: .top)
                            .opacity(chromeOpacity)
                    }
                    VStack(spacing: 6) {
                        bar
                            // Collapsed, the pill rises into the 44 pt band; centred in the bar it hung 6 pt below.
                            .offset(y: padToolbar ? -10 * collapse : 0)
                        if showsStrip, !collapsed {
                            tabStrip
                                .padding(.leading, max(16, insets.leading))
                                .padding(.trailing, max(16, insets.trailing))
                                .opacity(chromeOpacity * (1 - collapse))
                                // On iPad it rides up under the bar with the shrinking band, not fading over the page.
                                .offset(y: padToolbar ? -(Self.stripHeight + 6) * collapse : 0)
                                .zIndex(-1)
                                .transition(.opacity)
                        }
                        Spacer(minLength: 0)
                    }
                    // The bar and the strip follow the band's colour, not the page under it.
                    .environment(\.colorScheme, padToolbar ? tab.toolbarScheme ?? colorScheme : colorScheme)
                    .padding(.top, insets.top)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        bar.padding(.bottom, insets.bottom)
                            .offset(y: collapse * collapseDrop(insets))
                            // Private's overview is always dark: left to the end, the bar darkened in one frame.
                            .environment(\.colorScheme, showsOverviewBar && tab.isPrivate ? .dark : colorScheme)
                    }
                    if sideRail {
                        // As the system lays out bars beside a side camera: the tab buttons go in its column.
                        VStack(spacing: 10) {
                            Spacer(minLength: 0)
                            // Navigation first, as the HIG orders a vertical toolbar, apart from the actions.
                            if tab.canGoBack || tab.canGoForward {
                                railHistory(tab)
                                    .padding(.bottom, 10)
                                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                            }
                            iconButton("plus", action: onNewTab)
                                .frame(width: 48, height: 48)
                                .glassEffect(.regular.interactive(), in: .circle)
                            tabsButton()
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .instantOnChange(of: tab.id)
                        .animation(.snappy, value: [tab.canGoBack, tab.canGoForward], tab: tab.id)
                        .modifier(FadeInPlace(progress: collapse))
                        .allowsHitTesting(collapse < 0.5)
                        .opacity(chromeOpacity)
                        .frame(width: insets.trailing)
                        .padding(.bottom, insets.bottom)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
        }
        .ignoresSafeArea()
        // Restored tabs load their page only once shown.
        .onChange(of: browser.selectedID, initial: true) { browser.selected.loadIfNeeded() }
        .onChange(of: pageInsets(insets).top, initial: true) { onStartPageTop($1) }
        .onChange(of: clearanceZone, initial: true) {
            CameraClearance.shared.update($1, in: browser.tabs.compactMap(\.existingWebView))
        }
        // Only a real load: sites rewrite their address while scrolling, which kept popping the bar open.
        .onChange(of: tab.pageURL) { if tab.isLoading { withAnimation(.snappy) { expand() } } }
        .onChange(of: browser.selectedID) { expand() }
        .onChange(of: tab.isLoading) { if !tab.isLoading { browser.save() } }
        // As the bar's New Tab button and the tabs menu's Close Tab do.
        .onChange(of: tab.pullRelease) { _, release in
            guard let release else { return }
            pullSettle = PullSettle(tabID: tab.id, action: release.action, drop: release.distance)
            tab.pullRelease = nil
            settlePull(release.action)
        }
        // An address change without a page load (a site's own navigation) gets no didFinish to check on.
        .task(id: tab.pageURL) {
            guard (try? await Task.sleep(for: .seconds(1.2))) != nil, !tab.isLoading else { return }
            await tab.checkReaderable()
        }
        .task(id: tab.isReaderable ? tab.pageURL : nil) {
            guard tab.isReaderable, !inlineSearch else { return }
            let id = tab.id
            withAnimation(.smooth(duration: 0.4)) { readerAnnounced = id }
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(.smooth(duration: 0.4)) { if readerAnnounced == id { readerAnnounced = nil } }
        }
        // Switching tabs swaps whose offset this is: the jump between two pages is not a scroll.
        .background {
            ScrollWatch(tab: tab) { old, new in
                guard scrollTab == browser.selectedID else { scrollTab = browser.selectedID; return }
                handleScroll(from: old, to: new)
            }
            // Here, not on the bar: turning the phone rebuilds the bar, and its gesture never ends.
            .onChange(of: dragging) { if !dragging { cancelDrag() } }
            .onChange(of: landscape) { if dragAxis != nil { cancelDrag() } }
            // The sheet ends in its dismissal; the bar and the panel end here, not on the bar, which the deck
            // removes. A turn to landscape moves the search into the sheet without ending it.
            .onChange(of: search == nil) {
                if search == nil, searchLayout != .sheet { searchGone() }
            }
            .onChange(of: searchLayout, initial: true) { liveLayout = searchLayout }
        }
        .onChange(of: tab.isTouching) { fingerChanged() }
        // These sheets sit above the locked page's cover and would keep showing the private tab.
        .onChange(of: browser.privateLocked) {
            guard browser.privateLocked, tab.isPrivate else { return }
            PageDialog.dismiss()
            // Keys would still reach the hidden page: a hardware keyboard's typing, scrolling and Find.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            reader = nil
            showPageSheet = false
            PageShare.dismiss()
            // Dropped first, or the search ending below hands it back over the locked page.
            browser.intelligenceRequest = nil
            intelligenceSearch = nil
            search = nil
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showDownloads) { NavigationStack { DownloadsView() } }
        // Presented here, beside the address capsule it grows out of: from the root the zoom found no
        // source and grew from the middle of the screen.
        .sheet(item: sheetSearch, onDismiss: searchGone) { mode in
            // Turned upright, the sheet goes and its keyboard with it: that is no close, the panel takes over.
            NewTabView(mode: mode, onOpen: onSearchOpen) { if liveLayout == .sheet { search = nil } }
                .background(SheetLeaving(action: onSearchLeave))
                .modifier(ZoomFromSource(id: mode == .edit ? "address" : nil, namespace: sheetSource))
        }
        // One sheet from the hold's peek to the glance: a peek drawn apart was covered by a second sheet sliding up.
        .sheet(isPresented: browser.linkSheetShown) {
            if let page = browser.sheetPages.first { LinkSheet(page: page, depth: 0).id(page.id) } else { LinkPeekSheet() }
        }
        .sheet(item: $intelligenceSearch) { request in
            IntelligenceSearchView(request: request) { url in
                intelligenceSearch = nil
                browser.open(url, in: request.tab.spaceID)
            }
        }
        .sheet(isPresented: $showPageSheet, onDismiss: runPageAction) {
            // The system's zoom transition: the sheet grows out of whatever opened it, and shrinks back.
            PageSheet(tab: tab, isTranslated: tab.isTranslated, sendTargets: account.sendTargets,
                      offersEssentials: folderEditor.offersEssentials(tab)) {
                pageAction = $0
            }
            .modifier(ZoomFromSource(id: "address", namespace: sheetSource))
        }
        .onChange(of: readerDue) {
            guard readerDue != nil else { return }
            // Once per load: left set, every switch back to this tab opened Reader again.
            tab.readerRequest = nil
            openReader(on: tab)
        }
        .fullScreenCover(item: $reader) { article in
            ReaderView(article: article) { browser.selected.load($0) }
        }
        .alert(item: $sendResult) { result in
            switch result {
            case .sent(let name): Alert(title: Text("Sent to \(NewTabView.shortName(name))"))
            case .failed: Alert(title: Text("Couldn't Send the Tab"), message: Text("Check the connection and try again."))
            }
        }
        .translationTask(translation) { session in
            translating = true
            defer { translating = false }
            let translated = browser.selected
            do {
                // Shows the language download sheet first if the model isn't on the phone yet.
                try await session.prepareTranslation()
                try await PageTranslator.translate(translated.webView, with: session)
            } catch {
                // Earlier batches may already be in the page.
                translated.isTranslated = false
                await PageTranslator.restore(translated.webView)
                translationFailed = true
            }
        }
        // The first translation loads the language model and can take a few seconds.
        .overlay(alignment: .top) {
            if translating {
                Label("Translating…", systemImage: "translate")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.top, safeInsets.top + 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: translating)
        .alert("New Folder", isPresented: Binding(get: { folderFor != nil }, set: { if !$0 { folderFor = nil } })) {
            TextField("Name", text: $folderName)
            Button("Create") {
                if let tab = folderFor {
                    folderEditor.newFolder(named: folderName, with: tab, in: zenSpace(of: tab))
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(ZenFolderEditor.newFolderNote(for: folderFor))
        }
        .alert("Already in Your Language", isPresented: $alreadyTranslated) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This page is already in the language it would be translated into.")
        }
        .alert("Couldn't Translate the Page", isPresented: $translationFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The page may already be in your language, or its language isn't available for translation.")
        }
        .alert("Can't Translate \(unsupportedLanguage ?? "")", isPresented: Binding(
            get: { unsupportedLanguage != nil }, set: { if !$0 { unsupportedLanguage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Apple's translator on iPhone doesn't support this language yet.")
        }
        .alert("Reader Isn't Available", isPresented: $readerUnavailable) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This page has no article to show on its own.")
        }
    }

    private func runPageAction() {
        guard let action = pageAction else { return }
        pageAction = nil
        let tab = browser.selected
        switch action {
        case .find:
            tab.webView.findInteraction?.presentFindNavigator(showingReplace: false)
        case .pin:
            folderEditor.togglePin(tab)
        case .essential:
            folderEditor.toggleEssential(tab)
        case .reader:
            openReader(on: tab, asked: true)
        case .translate(let target):
            Task { await startTranslation(of: tab, to: target) }
        case .showOriginal:
            showOriginal(tab)
        case .downloads:
            showDownloads = true
        case .settings:
            showSettings = true
        case .send(let device):
            guard let url = tab.pageURL else { return }
            Task { sendResult = await account.send(url, title: tab.title, to: device) ? .sent(device.displayName) : .failed }
        case .openExtension(let id):
            ExtensionManager.shared.performAction(id, for: tab)
        }
    }

    private func isLocked(_ tab: BrowserTab) -> Bool { tab.isPrivate && browser.privateLocked }

    /// A site's Always Use Reader waits for the unlock: Reader covers the lock.
    private var readerDue: URL? { isLocked(browser.selected) ? nil : browser.selected.readerRequest }

    /// Reading a long article out takes a while: meanwhile the user may have left the tab, or its lock come up.
    private func openReader(on tab: BrowserTab, asked: Bool = false) {
        // Not the address: a page may rewrite its own while it is read.
        let commit = tab.lastCommit
        Task {
            let article = await ReaderArticle.extract(from: tab.webView)
            guard browser.selected === tab, !isLocked(tab) else {
                // Opens once the tab is back in front, unless it has gone on to another page.
                if !asked, tab.lastCommit == commit { tab.readerRequest = tab.pageURL }
                return
            }
            // Read out of a page that has since gone on to another.
            guard asked || tab.lastCommit == commit else { return }
            reader = article
            if asked { readerUnavailable = article == nil }
        }
    }

    /// Translates from the page's own language into `target`; a page already in it is left alone.
    private func startTranslation(of tab: BrowserTab, to target: Locale.Language) async {
        let source = await PageTranslator.pageLanguage(tab.webView)
        if let source, source.languageCode == target.languageCode {
            alreadyTranslated = true
            return
        }
        // Apple's on-device translator covers about twenty languages; say which one it lacks.
        if let source, await LanguageAvailability().status(from: source, to: target) == .unsupported {
            unsupportedLanguage = Locale.current.localizedString(forIdentifier: source.minimalIdentifier)
                ?? source.minimalIdentifier
            return
        }
        tab.isTranslated = true
        let configuration = TranslationSession.Configuration(source: source, target: target)
        if translation == configuration {
            translation?.invalidate()
        } else {
            translation = configuration
        }
    }

    /// The page's obscured edges: under the bar and the status bar, or in landscape under the top chrome.
    private func pageInsets(_ insets: EdgeInsets) -> UIEdgeInsets {
        if landscape {
            return UIEdgeInsets(top: insets.top + topChromeHeight, left: 0, bottom: insets.bottom, right: 0)
        }
        // Follows the bar as it shrinks, as in Safari: switching only once it settled left fixed footers
        // floating above the pill for a moment.
        let full = Self.barHeight + insets.bottom
        let bottom = insets.bottom > 0 ? full + (Self.collapsedInset - full) * collapse : full
        return UIEdgeInsets(top: insets.top, left: 0, bottom: bottom.rounded(), right: 0)
    }

    /// The page's obscured edges with the bar collapsed and expanded, for the sizes of vh, lvh and svh. Unset, they
    /// were the whole screen, and a menu 100vh tall ran under the bar out of reach.
    private func viewportInsets(_ insets: EdgeInsets) -> (min: UIEdgeInsets, max: UIEdgeInsets) {
        let full = pageInsets(insets)
        guard !landscape, insets.bottom > 0 else { return (full, full) }
        var collapsed = full
        collapsed.bottom = Self.collapsedInset
        var expanded = full
        expanded.bottom = Self.barHeight + insets.bottom
        return (collapsed, expanded)
    }

    /// The find bar is at the bottom of the screen; a bar at the top stays clear of it.
    private var yieldsToFind: Bool { browser.selected.isFinding && !landscape }

    /// The search is in the bar's place, not in the sheet or the panel.
    private var inlineSearch: Bool { searchLayout == .bar }

    /// The search the sheet shows: none where the bar or the panel holds it.
    private var sheetSearch: Binding<NewTabView.Mode?> {
        // A turn upright drops the sheet for the panel: that dismissal must not end the search.
        Binding(get: { searchLayout == .sheet ? search : nil }, set: { if $0 != nil || liveLayout == .sheet { search = $0 } })
    }

    /// Every way search ends, sheet or not: it hands over an Intelligence Search and lets a held tile grow.
    private func searchGone() {
        TileZoom.sheetGone()
        intelligenceSearch = browser.intelligenceRequest
        browser.intelligenceRequest = nil
    }

    private var bar: some View {
        bottomBar
            .padding(.leading, max(16, safeInsets.leading))
            .padding(.trailing, max(16, safeInsets.trailing))
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .padding(.top, 8)
            // The search field stands in its place while editing.
            .opacity(inlineSearch ? 0 : morphsToOverview ? 1 : chromeOpacity)
            // So does the system's find bar, whose glass over the bar's showed both.
            .animation(.easeOut(duration: 0.2)) { $0.opacity(yieldsToFind ? 0 : 1) }
            .allowsHitTesting(!inlineSearch)
            .contentShape(.rect)
            // High priority so interactive glass on the buttons doesn't swallow the drag; taps still pass.
            .highPriorityGesture(liftGesture)
            // Let go as the overview's bar, it lets touches through to the real one. Not sooner: it carries the lift
            // itself. After the gesture, or that still caught them.
            .allowsHitTesting(lifting || !showsOverviewBar && !yieldsToFind)
            // The field closing onto the bar lands the host, so the bar must show the host, not the announcement.
            .onChange(of: inlineSearch) { if inlineSearch { readerAnnounced = nil } }
            .onChange(of: sheetsDismissed) {
                reader = nil
                showPageSheet = false
                showSettings = false
                showDownloads = false
                intelligenceSearch = nil
            }
            .onChange(of: browser.tabs.count) {
                let open = Set(browser.tabs.map(\.id))
                hostOffsets = hostOffsets.filter { open.contains($0.key) }
                hostSlots = hostSlots.filter { open.contains($0.key) }
                labelWidths = labelWidths.filter { open.contains($0.key) }
            }
    }

    /// A cancelled drag never reaches onEnded; settle back instead of freezing mid-swipe.
    private func cancelDrag() {
        dragIgnored = false
        guard let axis = dragAxis else { return }
        dragAxis = nil
        if axis == .horizontal { onSwipeEnd(0, 0) } else { onLiftEnd(.zero, .zero) }
    }

    /// Where the neighbouring tab's controls sit relative to the current ones, one page away.
    private var neighbourOffset: CGFloat? {
        guard swipeX != 0, swipeNeighbour != nil || swipeOpensNewTab else { return nil }
        return (swipeX > 0 ? -1 : 1) * (pageWidth + BrowserView.swipeGap)
    }

    // MARK: - Bottom bar

    /// Upright on an iPhone the overview's bar is in the same place, so this one turns into it; elsewhere it fades.
    private var morphsToOverview: Bool { !landscape && !sideRail }

    /// The `lift` by which the bar has turned into the overview's.
    static let barReach: CGFloat = 0.34

    /// The bar's own way to the overview, 0 to 1: over before the page lands, and far enough as the symbols swap
    /// that the drops hold them apart.
    private func overviewShare(_ lift: CGFloat) -> CGFloat {
        guard morphsToOverview else { return 0 }
        let t = min(1, max(0, lift / Self.barReach))
        return t * t * (3 - 2 * t)
    }

    /// The bar shows the overview's symbols and text, whatever shape its glass is in.
    private var showsOverviewBar: Bool { morphsToOverview && !fromTile && rise.passedCommit }

    /// Room for the page's own symbols and text: whole wherever a finger can hold them, gone as the drops part.
    private func pageRoom(_ m: CGFloat) -> CGFloat { 1 - (m - overviewShare(liftCommit)) / 0.25 }
    private func overviewRoom(_ m: CGFloat) -> CGFloat { 1 - (overviewShare(liftCommit) - m) / 0.25 }

    /// One progress value lays out the whole bar, as in Safari: the address capsule shrinks to the pill
    /// around its label while the buttons fade in place. Nothing is inserted or removed mid-way.
    @ViewBuilder private var bottomBar: some View {
        let tab = browser.selected
        GeometryReader { geo in
            let made = Made()
            Observing {
                Morphing(progress: collapse, shrink: swipeShrink, arrive: arriving ? 1 : 0, lift: lift, made: made) { collapse, s, a, lift in
                    let m = overviewShare(lift)
                    // A collapsed bar opens on its way to the overview, whose bar has one size.
                    let p = collapse * (1 - m)
                    // The address capsules share one glass container, so the system morphs them as liquid:
                    // a leaving one shrinks away and the arriving one grows out of nothing, blending where
                    // they meet. Buttons stay outside it: inside one, a glass view's opacity is ignored.
                    let currentRel = swipeRel(swipeX)
                    let neighbourRel = neighbourOffset.map { swipeRel(swipeX + $0) } ?? 0
                    let offsets = swipeOffsets(p: p, s: s, a: a, width: geo.size.width,
                                               vanish: (Self.vanish(currentRel) * Self.leaving(a), Self.vanish(neighbourRel)))
                    ZStack(alignment: .leading) {
                        if !sideRail {
                            historyButtons(tab, p: p, m: m, rel: currentRel, offset: offsets.current)
                                .opacity(max(0, 1 - a * 2))
                                .shownAfterSearch(inlineSearch)
                                .instantOnChange(of: tab.id)
                            if neighbourOffset != nil, let neighbour = swipeNeighbour {
                                historyButtons(neighbour, p: p, m: 0, rel: neighbourRel, offset: offsets.neighbour)
                                    .allowsHitTesting(false)
                            }
                        }
                        // No GlassEffectContainer: inside one the capsule's glass could not be a zoom source.
                        ZStack(alignment: .leading) {
                            // Keyed by tab, so a landing neighbour stays the same view as it becomes current: rebuilt,
                            // its glass and paste control redrew a frame late on a phone.
                            ForEach(capsuleTabs) { shown in
                                let current = shown.id == tab.id
                                // A neighbour is compact while it comes in; it opens as a released swipe carries it home.
                                tabCapsule(shown, live: current, collapse: collapse, p: p, m: current ? m : 0, s: current ? s : 1 - a, width: geo.size.width,
                                           rel: current ? currentRel : neighbourRel,
                                           vanish: current ? Self.vanish(currentRel) * Self.leaving(a) : Self.vanish(neighbourRel),
                                           offset: current ? offsets.current : offsets.neighbour)
                                    .allowsHitTesting(current)
                            }
                            if neighbourOffset != nil, swipeNeighbour == nil {
                                newTabCapsule(p: p, s: 1, width: geo.size.width,
                                              vanish: Self.vanish(neighbourRel), offset: offsets.neighbour)
                                    .allowsHitTesting(false)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        trailingButtons(p: p, m: m)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .frame(height: 48)
                    // The collapsed bar hangs lower than the overview's.
                    .offset(y: -collapse * m * collapseDrop(safeInsets))
                }
            }
        }
        .animation(.snappy, value: [tab.canGoBack, tab.canGoForward], tab: tab.id)
        // Not in the state's initial value: that runs on every PageView init, two pasteboard calls a frame.
        .onAppear { canPaste = PasteAndGo.clipboardHasText }
        .onReceive(NotificationCenter.default.publisher(for: UIPasteboard.changedNotification)) { _ in
            canPaste = PasteAndGo.clipboardHasText
        }
        // Another app's copy posts nothing here.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            canPaste = PasteAndGo.clipboardHasText
        }
    }

    /// The selected tab, then the swipe neighbour while one is beside it.
    private var capsuleTabs: [BrowserTab] {
        guard neighbourOffset != nil, let neighbour = swipeNeighbour else { return [browser.selected] }
        return [browser.selected, neighbour]
    }

    private var trailingWidth: CGFloat { sideRail ? 0 : landscape ? 106 : 48 }

    private var sideRail: Bool { BrowserView.sideRail(safeInsets) }

    /// Where a site's controls are moved out from under the Duo's camera pill; none when the page stops at the column.
    private var clearanceZone: CameraClearance.Zone? {
        guard sideRail, fullWidthPages, pageWidth > 0 else { return nil }
        let bottom = CameraClearance.pillHeight(wideScreen: wideScreen) - pageInsets(safeInsets).top
        guard bottom > 0 else { return nil }
        return .init(left: pageWidth - safeInsets.trailing + CameraClearance.pillInset, bottom: bottom, viewWidth: pageWidth)
    }

    /// Back and forward buttons beside the address; none in the bar when the camera column holds them.
    private func barHistory(_ tab: BrowserTab) -> Int {
        sideRail ? 0 : (tab.canGoBack ? 1 : 0) + (tab.canGoForward ? 1 : 0)
    }

    /// The bar width a tab's back and forward take beside its capsule.
    private func historyWidth(_ tab: BrowserTab) -> CGFloat {
        let history = barHistory(tab)
        return history > 0 ? historyButtonWidth(tab) * CGFloat(history) + 10 : 0
    }

    /// A lone back button is as wide as it is tall, so its glass is a circle like the tabs button's, not an oval.
    private func historyButtonWidth(_ tab: BrowserTab) -> CGFloat {
        barHistory(tab) == 1 ? 48 : 44
    }

    /// Where a tab's capsule sits in the bar, before any swipe offset.
    /// As shown: `vanish` of its width, kept centred.
    private func capsuleFrame(for tab: BrowserTab?, p: CGFloat, s: CGFloat, width: CGFloat,
                              vanish: CGFloat = 1) -> (x: CGFloat, width: CGFloat) {
        let frame = capsuleFrame(p: p, s: s, compact: tab.map(compactWidth) ?? 220,
                                 leading: tab.map(historyWidth) ?? 0, width: width)
        let shown = frame.width * vanish
        return (frame.x + (frame.width - shown) / 2, shown)
    }

    /// Swipe offsets for the current and neighbouring capsules. Neither passes the tabs button: the one on
    /// the right stops short of it, and the one on the left stops short of that one.
    private func swipeOffsets(p: CGFloat, s: CGFloat, a: CGFloat, width: CGFloat,
                              vanish: (current: CGFloat, neighbour: CGFloat)) -> (current: CGFloat, neighbour: CGFloat) {
        let gap: CGFloat = 12
        let limit = width - trailingWidth - gap
        var current = barOffset(swipeX, width: width, s: s)
        guard let neighbourOffset else { return (min(current, limit - capsuleRight(browser.selected, p: p, s: s, width: width)), 0) }
        var neighbour = barOffset(swipeX + neighbourOffset, width: width, s: s)
        let mine = capsuleFrame(for: browser.selected, p: p, s: s, width: width, vanish: vanish.current)
        let theirs = capsuleFrame(for: swipeNeighbour, p: p, s: swipeNeighbour == nil ? 1 : 1 - a, width: width,
                                  vanish: vanish.neighbour)
        // A pill keeps clear of the other only as much as the other is still there, and not once a
        // released swipe lands (`a`): so when one shrinks away, landing or cancelled, the remaining one
        // eases to its place instead of snapping there the moment the other is gone.
        func easing(_ free: CGFloat, _ held: CGFloat, other: CGFloat) -> CGFloat {
            held + (free - held) * max(a, 1 - other)
        }
        if neighbourOffset < 0 {
            // Neighbour on the left, current on the right.
            current = min(current, limit - (mine.x + mine.width))
            neighbour = easing(neighbour, min(neighbour, mine.x + current - gap - (theirs.x + theirs.width)),
                               other: vanish.current)
        } else {
            neighbour = min(neighbour, limit - (theirs.x + theirs.width))
            current = easing(current, min(current, theirs.x + neighbour - gap - (mine.x + mine.width)),
                             other: vanish.neighbour)
        }
        return (current, neighbour)
    }

    private func capsuleRight(_ tab: BrowserTab, p: CGFloat, s: CGFloat, width: CGFloat) -> CGFloat {
        let frame = capsuleFrame(for: tab, p: p, s: s, width: width)
        return frame.x + frame.width
    }

    /// Capsules narrow with the finger over the first stretch of a swipe, as in Safari, not all at once.
    private var swipeShrink: CGFloat {
        min(1, abs(swipeX) / 140)
    }

    /// How far a tab's page is from home, in pages: 0 shown, ±1 one page aside.
    private func swipeRel(_ pageOffset: CGFloat) -> CGFloat {
        pageOffset / max(pageWidth + BrowserView.swipeGap, 1)
    }

    /// As in Safari the compact capsules travel within the bar, not with their pages: the leaving one
    /// slides under the buttons on one side while the arriving one comes out from under the other.
    private func barOffset(_ pageOffset: CGFloat, width: CGFloat, s: CGFloat) -> CGFloat {
        // A page apart, pills sit side by side with a gap, however long their addresses; the current
        // one counts at its present width, as it is still narrowing early in a swipe.
        let tab = browser.selected
        let full = padToolbar
            ? capsuleFrame(p: 0, s: 0, compact: 0, leading: historyWidth(tab), width: width).full
            : max(0, width - historyWidth(tab) - trailingWidth - 12)
        let current = full + (min(compactWidth(tab), full) - full) * s
        let spacing = max(width * 0.45, (current + (swipeNeighbour.map(compactWidth) ?? 220)) / 2 + 16)
        return swipeRel(pageOffset) * spacing
    }

    private func trailingButtons(p: CGFloat, m: CGFloat) -> some View {
        HStack(spacing: 10) {
            if landscape {
                iconButton("plus", action: onNewTab)
                    .frame(width: 48)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            if !sideRail {
                // Landscape already has its own + beside it.
                cornerFace(plus: cornerButton == .newTab && !landscape, m: m)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
        }
        .modifier(FadeInPlace(progress: p))
        .allowsHitTesting(p < 0.5)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { trailingButtonsMinX = $0 }
    }

    /// The overview has + here: this one grows to its size, and the tabs count turns into it.
    @ViewBuilder private func cornerFace(plus: Bool, m: CGFloat) -> some View {
        if plus {
            tabsButton(plus: true).scaleEffect(1 + (Self.overviewSymbolScale - 1) * m)
        } else {
            tabsButton().pageSwap(!showsOverviewBar, room: pageRoom(m), scheme: colorScheme)
                .overlay { overviewSymbol("plus", m: m) }
        }
    }

    /// The overview's symbols are title 3, the page's body.
    private static let overviewSymbolScale: CGFloat = 20 / 17

    private func overviewSymbol(_ name: String, m: CGFloat) -> some View {
        Image(systemName: name).font(.title3)
            .foregroundStyle(.primary)
            .frame(width: 48, height: 48)
            .barSwap(showsOverviewBar, room: overviewRoom(m))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// A capsule's width share by its distance from home: whole until 0.56 of a page away, then
    /// shrinking to nothing a little before a page away, so a spring's slow tail leaves no sliver.
    private static func vanish(_ rel: CGFloat) -> CGFloat {
        min(1, max(0, (0.92 - abs(rel)) * 2.8))
    }

    /// The leaving capsule's share of its width as a released swipe lands: gone by under half the way,
    /// so no sliver of it is left beside the arriving bar.
    private static func leaving(_ a: CGFloat) -> CGFloat {
        max(0, 1 - a * 2.2)
    }

    /// Content shows only near home, so the leaving address fades out and the arriving one in.
    private static func presence(_ rel: CGFloat) -> CGFloat {
        max(0, 1 - abs(rel) * 1.8)
    }

    /// Back and forward of a tab, `offset` away from home, beside its capsule.
    @ViewBuilder
    private func historyButtons(_ tab: BrowserTab, p: CGFloat, m: CGFloat, rel: CGFloat, offset: CGFloat) -> some View {
        if tab.canGoBack || tab.canGoForward {
            HStack(spacing: 0) {
                if tab.canGoBack {
                    historyButton("chevron.backward", items: tab.webView.backForwardList.backList.reversed(), tab: tab,
                                  width: historyButtonWidth(tab)) {
                        browser.goBack()
                    }
                }
                if tab.canGoForward {
                    historyButton("chevron.forward", items: tab.webView.backForwardList.forwardList, tab: tab,
                                  width: historyButtonWidth(tab)) {
                        browser.goForward()
                    }
                }
            }
            .modifier(ClipBefore(x: contentLimit))
            .pageSwap(!showsOverviewBar, room: pageRoom(m), scheme: colorScheme)
            // Narrows to the overview's Settings.
            .frame(width: { $0 + (48 - $0) * m }(historyWidth(tab) - 10), alignment: .leading)
            .clipShape(.capsule)
            .overlay { overviewSymbol("gear", m: m) }
            .glassEffect(.regular.interactive(), in: .capsule)
            .modifier(FadeInPlace(progress: p))
            .opacity(Self.presence(rel))
            .transition(.opacity.combined(with: .scale(scale: 0.8)))
            .allowsHitTesting(p < 0.5)
            .offset(x: offset)
        }
    }

    /// A tab's address capsule, `offset` away from home and `vanish` of its width, kept centred.
    /// `live` is the selected tab's; the other is a swipe neighbour's.
    private func tabCapsule(_ tab: BrowserTab, live: Bool, collapse: CGFloat, p: CGFloat, m: CGFloat, s: CGFloat, width: CGFloat,
                            rel: CGFloat, vanish: CGFloat, offset: CGFloat) -> some View {
        let base = capsuleFrame(p: p, s: s, compact: compactWidth(tab),
                                leading: historyWidth(tab), width: width)
        let shown = base.width * vanish
        // The overview's bar: Settings, More and the switcher up to +, 10 pt apart.
        let x = base.x + (base.width - shown) / 2, start: CGFloat = barHistory(tab) > 0 ? 48 + BarGlass.gap : 0
        let switcher = width - 48 - BarGlass.gap - start
        return addressCapsule(tab, live: live, collapse: collapse, p: p, m: m, s: s, presence: Self.presence(rel),
                              frame: (x + (start - x) * m, shown + (switcher - shown) * m, base.full), switcher: switcher)
            // Its width, label and buttons: the old page's host and arrow space faded out over a new tab.
            .instantOnChange(of: tab.id)
            .offset(x: offset)
    }

    /// The capsule's x and width: the space between the buttons when full (capped and centred on a wide
    /// screen, as in Safari), the pill centred on the screen when collapsed, and linear in between.
    /// While swiping (`s`) it narrows to `compact` around its centre, as Safari's does.
    private func capsuleFrame(p: CGFloat, s: CGFloat, compact: CGFloat, leading: CGFloat,
                              width: CGFloat) -> (x: CGFloat, width: CGFloat, full: CGFloat) {
        // The 12 pt gap swipeOffsets keeps before the tabs button: with 10 it pushed the capsule 2 pt left.
        // On an iPad it is centred on the screen, as in Safari, not in the space the buttons leave.
        let side = padToolbar ? max(leading, trailingWidth + 12) : 0
        let available = padToolbar ? max(0, width - side * 2) : max(0, width - leading - trailingWidth - 12)
        let full = landscape ? min(available, 560) : available
        let fullX = (padToolbar ? side : leading) + (available - full) / 2
        let open = full + (min(compact, full) - full) * s
        let openX = fullX + (full - open) / 2
        return (openX + ((width - pillWidth) / 2 - openX) * p, open + (pillWidth - open) * p, full)
    }

    /// A capsule just wide enough for the tab's address.
    private func compactWidth(_ tab: BrowserTab) -> CGFloat {
        (labelWidths[tab.id] ?? 160) + 40
    }

    /// Text and icons end at the tabs button while a capsule slides under it.
    private var contentLimit: CGFloat {
        collapse > 0 ? .infinity : trailingButtonsMinX - 4
    }

    /// The bar of the new tab a swipe past the last one brings in.
    private func newTabCapsule(p: CGFloat, s: CGFloat, width: CGFloat, vanish: CGFloat, offset: CGFloat) -> some View {
        let base = capsuleFrame(p: p, s: s, compact: 220, leading: 0, width: width)
        let frame = (x: base.x + base.width * (1 - vanish) / 2, width: base.width * vanish, full: base.full)
        return HStack(spacing: 0) {
            // As a blank tab's own bar shows it.
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).frame(width: 44, height: 48)
            Text("Search or enter address")
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .frame(width: frame.full)
        .modifier(ClipBefore(x: contentLimit))
        .opacity(max(0, 1 - p * 2))
        .frame(width: frame.width, height: min(48 - 12 * p, frame.width))
        .clipShape(.capsule)
        .glassEffect(.regular, in: .capsule)
        .offset(x: frame.x + offset)
    }

    /// One glass capsule for both states. The bar's icons fade out over the first half while its host
    /// label shrinks to the pill's size and drifts to the centre, staying readable throughout.
    private func addressCapsule(_ tab: BrowserTab, live: Bool, collapse: CGFloat, p: CGFloat, m: CGFloat, s: CGFloat, presence: CGFloat,
                                frame: (x: CGFloat, width: CGFloat, full: CGFloat), switcher: CGFloat) -> some View {
        // Icons give way to the address as the capsule narrows, whether collapsing or swiping.
        // Not `p`: a pill opening on its way to the overview has none to show.
        let compacting = max(collapse, s)
        let height = min(48 - 12 * p, frame.width)
        // Settings splits off too when no back button's glass is there to become it.
        let drops = (barHistory(tab) == 0 ? ["gear"] : []) + (overviewBar.hasMore ? ["ellipsis"] : [])
        let glass = BarGlass(drops: drops.count, split: m)
        // Its final width from the start: sized by the glass, its text shrank to nothing as a swipe took the capsule
        // away, an animation that never ended, and the swipe hung.
        let still = SpaceSwitcherStill(bar: overviewBar, width: max(0, switcher - BarGlass.step(1, height: 48) * CGFloat(drops.count)))
        return ZStack {
            addressBar(tab, live: live, width: frame.full)
                .frame(width: frame.full)
                .opacity(max(0, 1 - compacting * 2) * presence)
                .allowsHitTesting(compacting < 0.5)
            hostLabel(tab)
                // The Address element reads the host; this drawn copy would read it twice.
                .accessibilityHidden(true)
                // Measured before the cap's frame, which takes all the width it is offered.
                .onGeometryChange(for: TabValue<CGFloat>.self) { TabValue(tab: tab.id, value: $0.size.width) } action: { label in
                    labelWidths[label.tab] = label.value
                    if live { pillWidth = label.value * Self.pillScale + 36 }
                }
                .frame(maxWidth: max(0, hostSlots[tab.id] ?? frame.full - 168))
                .scaleEffect(1 - (1 - Self.pillScale) * p)
                // Inside the offset, so the frame includes it.
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    if live, compacting == 0, m == 0 { browser.barHostFrame = $0 }
                }
                .offset(x: ((hostOffsets[tab.id] ?? 0) + blankLead(tab)) * (1 - compacting))
                .opacity(presence)
                .allowsHitTesting(false)
        }
        .modifier(ClipBefore(x: contentLimit))
        .pageSwap(!showsOverviewBar, room: pageRoom(m), scheme: colorScheme)
        // No taller than wide: glass at zero width still draws a full-height line, which merged with the arriving capsule.
        .frame(width: frame.width, height: height)
        .overlay(alignment: .leading) {
            // Always there for the current tab: put in as the bar swaps, it had nothing to fade in from.
            if live, morphsToOverview {
                ZStack(alignment: .leading) {
                    ForEach(Array(drops.enumerated()), id: \.element) { index, symbol in
                        overviewSymbol(symbol, m: m).offset(x: BarGlass.step(m, height: height) * CGFloat(index))
                    }
                    still.labels.barSwap(showsOverviewBar, room: overviewRoom(m))
                        .frame(width: frame.width, alignment: .trailing)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .clipShape(glass)
        .contentShape(.capsule)
        // Only on the collapsed pill: always on, it took the touch from Paste and Go, a system control.
        .gesture(TapGesture().onEnded { if collapse > 0.5, !justLongPressed { withAnimation(.snappy) { expand() } } },
                 including: collapse > 0.5 ? .all : .subviews)
        // On the whole capsule, alongside its taps and the glass's own touch handling, so it fires on a
        // real finger anywhere on it, collapsed or not.
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in
            guard live else { return }
            longPressed = .now
            showPageSheet = true
        })
        .haptic(.impact(weight: .medium), trigger: showPageSheet) { _, new in new && live }
        // Loading progress runs along the field's bottom edge, as in Safari.
        .overlay(alignment: .bottom) { LoadingLine(tab: tab).barSwap(!showsOverviewBar, room: pageRoom(m)) }
        .glassEffect(.regular.interactive(), in: glass)
        // Over the glass, as in the overview's bar.
        .overlay(alignment: .trailing) {
            if live, morphsToOverview {
                still.pill.barSwap(showsOverviewBar, room: overviewRoom(m)).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        // On the glass, so sheets morph glass to glass: inside it UIKit filled the morph with black.
        .modifier(SheetSource(id: "address", namespace: sheetSource, enabled: live))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            guard live, m == 0 else { return }
            addressFrame = $0
            if compacting == 0 { browser.barCapsuleFrame = $0 }
        }
        .offset(x: frame.x)
    }

    /// A blank tab's prompt sits at the slot's left, where the search field puts it: centred, it jumped on a tap.
    private func blankLead(_ tab: BrowserTab) -> CGFloat {
        guard tab.url == nil, let slot = hostSlots[tab.id], let label = labelWidths[tab.id] else { return 0 }
        return (min(label, slot) - slot) / 2
    }

    /// The pill's label size relative to the bar's: footnote against body.
    private static let pillScale: CGFloat = 13 / 17

    private func hostLabel(_ tab: BrowserTab) -> some View {
        HStack(spacing: 6) {
            if readerAnnounced == tab.id {
                // As in Safari: the address briefly says Reader is there, then comes back.
                // Drops its icon, then shrinks a little, when back and forward narrow the capsule.
                ViewThatFits {
                    Label("Reader Available", systemImage: "doc.plaintext")
                    Text("Reader Available").minimumScaleFactor(0.75)
                }
                .transition(.blurReplace)
            } else {
                // A blank tab's mark sits in the icon slot, where the search field has it.
                if tab.isPrivate, tab.url != nil { PrivateMark() }
                // A page's new window shows no address before its first commit, so it says it is loading.
                Text(tab.url?.displayHost ?? (tab.openerID == nil ? String(localized: "Search or enter address") : String(localized: "Loading…")))
                    // A long host keeps its end, the part that says whose site it is.
                    .truncationMode(tab.url == nil ? .tail : .head)
                    // A blank tab's prompt at full size, as the search field draws it: it shrank a little and jumped at the swap.
                    .minimumScaleFactor(tab.url == nil ? 1 : 0.8)
                    // A blank tab's prompt in the search field's placeholder colour: the bar's grey was a shade off.
                    .foregroundStyle(tab.url == nil ? AnyShapeStyle(Color(uiColor: .placeholderText)) : AnyShapeStyle(.primary))
                    .transition(.blurReplace)
                // A hidden twin on the right keeps the address centred, as in a regular tab.
                if tab.isPrivate, tab.url != nil { PrivateMark().hidden() }
            }
        }
        .lineLimit(1)
    }

    private func addressBar(_ tab: BrowserTab, live: Bool, width: CGFloat) -> some View {
        HStack(spacing: 0) {
            if tab.url == nil {
                // A blank tab has no page for the menu; the search icon stands in, so opening search swaps
                // nothing. A long press opens the menu.
                Group {
                    if tab.isPrivate { PrivateMark() } else if tab.openerID != nil { ProgressView() } else {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    }
                }
                    .frame(width: 44, height: 48)
                    .contentShape(.rect)
                    .onTapGesture { if !justLongPressed { search = .edit } }
                    // For VoiceOver it stays the page menu, which has no other button on a blank tab.
                    .accessibilityElement()
                    .accessibilityLabel("Page Menu")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { showPageSheet = true }
            } else {
                // The sheet grows out of the whole bar: the button has no glass of its own for the zoom to morph into.
                Button("Page Menu", systemImage: "line.3.horizontal") { showPageSheet = true }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 48)
            }
            // The label itself is drawn by hostLabel, which survives into the pill; this keeps its place.
            // A tap edits the address; a long press opens the page sheet.
            Color.clear
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(.rect)
                .onTapGesture { if !justLongPressed { search = .edit } }
                .accessibilityElement()
                .accessibilityLabel("Address")
                .accessibilityValue(tab.url?.displayHost ?? "")
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("address")
                // Keyed on the tab too: a new tab reuses this view, and an unchanged frame reported nothing for it.
                .onGeometryChange(for: TabValue<CGRect>.self) {
                    TabValue(tab: tab.id, value: $0.frame(in: .named(Self.addressSpace)))
                } action: { slot in
                    hostOffsets[slot.tab] = slot.value.midX - width / 2
                    hostSlots[slot.tab] = slot.value.width
                }
            // Smart buttons: shown only while the page needs them.
            // On a swipe neighbour too: they move the address, which landed in the wrong place without them.
            smartButtons(tab)
                .shownAfterSearch(inlineSearch)
            // Keyed on the address, not the loaded page: a tab still loading (restored, or just swiped
            // to) gets them at once, instead of later shifting the address when the page commits.
            if let url = tab.url {
                // Only the last gives way to back and forward, which cut even "duckduckgo.com" short.
                let actions = BarAction.decode(barActions).filter { action in
                    guard case .addon(let id) = action else { return true }
                    return !tab.isPrivate && ExtensionManager.shared.installed.contains { $0.id == id && $0.isEnabled }
                }
                ForEach(barHistory(tab) > 0 ? Array(actions.suffix(1)) : actions) { action in
                    barButton(action, tab: tab, url: url)
                }
                .shownAfterSearch(inlineSearch)
            } else if canPaste {
                // Where the search field has it, so the button stays put as the field lands here.
                PasteAndGo(engine: engine) { tab.load($0) }
                    .padding(.trailing, 16)
            }
        }
        .foregroundStyle(.primary)
        .animation(.snappy, value: tab.isReaderable, tab: tab.id)
        .animation(.snappy, value: DownloadManager.shared.active.first?.state)
        .coordinateSpace(.named(Self.addressSpace))
    }

    private static let addressSpace = "PageView.address"

    @ViewBuilder private func barButton(_ action: BarAction, tab: BrowserTab, url: URL) -> some View {
        switch action {
        case .share:
            Button(action.name, systemImage: action.symbol) { PageShare.present(url, of: tab) }
                .labelStyle(.iconOnly)
                .frame(width: 40, height: 48)
                .foregroundStyle(.primary)
        case .reload:
            if tab.isLoading {
                iconButton("xmark") { tab.webView.stopLoading() }
            } else {
                iconButton(action.symbol) { tab.reload() }
                    .accessibilityLabel(action.name)
            }
        case .find:
            iconButton(action.symbol) { tab.webView.findInteraction?.presentFindNavigator(showingReplace: false) }
                .accessibilityLabel(action.name)
        case .translate:
            if tab.isTranslated {
                iconButton("character.book.closed") { showOriginal(tab) }
                    .accessibilityLabel("Show Original")
            } else {
                // Into the page menu's chosen language; a page already in it gets the menu's alert.
                iconButton(action.symbol) {
                    Task { await startTranslation(of: tab, to: PageTranslator.target(translateTarget)) }
                }
                .accessibilityLabel(action.name)
            }
        case .addon(let id):
            if let item = ExtensionManager.shared.installed.first(where: { $0.id == id }) {
                Button { ExtensionManager.shared.performAction(id, for: tab) } label: {
                    ExtensionIcon(context: item.context).frame(width: 40, height: 48)
                }
                .accessibilityLabel(item.name)
            }
        }
    }

    private func showOriginal(_ tab: BrowserTab) {
        tab.isTranslated = false
        Task { await PageTranslator.restore(tab.webView) }
    }

    @ViewBuilder private func smartButtons(_ tab: BrowserTab) -> some View {
        if let download = DownloadManager.shared.active.first, download.id != dismissedDownload {
            Button("Downloads", systemImage: download.state == .failed ? "exclamationmark.circle"
                   : download.state == .finished ? "checkmark.circle" : "arrow.down.circle") {
                showDownloads = true
            }
            .labelStyle(.iconOnly)
            .symbolEffect(.pulse, isActive: download.state == .running)
            .contentTransition(.symbolEffect(.replace))
            .foregroundStyle(download.state == .failed ? AnyShapeStyle(.red) : AnyShapeStyle(.tint))
            // The state changes outside any animation, which the symbol's replace effect needs.
            .animation(.snappy, value: download.state)
            .frame(width: 40, height: 48)
            .transition(.scale.combined(with: .opacity))
            // A finished download's button lingers a moment, then melts away.
            .task(id: download.state == .running) {
                guard download.state != .running else { return }
                try? await Task.sleep(for: .seconds(3))
                withAnimation(.snappy) { dismissedDownload = download.id }
            }
        }
        if tab.isReaderable {
            Button("Reader", systemImage: "doc.plaintext") {
                openReader(on: tab, asked: true)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(.primary)
            .frame(width: 40, height: 48)
            .transition(.scale.combined(with: .opacity))
        }
    }

    /// `plus`: a tap opens a new tab, as in Arc Search, and the tabs move into the menu.
    private func tabsButton(plus: Bool = false) -> some View {
        // Tap shows the tabs; long press opens the menu from the button itself, as in Safari. A context
        // menu instead lifted the label out of its glass circle.
        Menu {
            if plus {
                Button("Show All Tabs", systemImage: "square.on.square") { onShowTabs() }
            } else {
                Button("New Tab", systemImage: "plus.square.on.square") { newTab(private: false) }
            }
            Button("New Private Tab", systemImage: "eyes") { newTab(private: true) }
            if !browser.recentlyClosed.isEmpty {
                Menu("Recently Closed", systemImage: "arrow.uturn.backward") {
                    ForEach(browser.recentlyClosed.prefix(10)) { closed in
                        Button(closed.title.isEmpty ? closed.url.host() ?? closed.url.absoluteString : closed.title) {
                            browser.reopen(closed)
                        }
                    }
                }
            }
            let current = browser.selected
            if current.url != nil, !current.fromZenFolder, !current.isTile(in: account.zenWorkspaces) {
                Button(current.isPinned ? "Unpin Tab" : "Pin Tab", systemImage: current.isPinned ? "pin.slash" : "pin") {
                    folderEditor.togglePin(current)
                }
                if folderEditor.offersEssentials(current) {
                    Button(current.zenEssentialID == nil ? "Add to Essentials" : "Remove from Essentials",
                           systemImage: current.zenEssentialID == nil ? "star" : "star.slash") { folderEditor.toggleEssential(current) }
                }
            }
            if let space = zenSpace(of: current) {
                FolderMenuItems(tab: current, space: space, editor: folderEditor) {
                    folderName = ""
                    folderFor = current
                }
            } else if current.spaceID == nil, current.url != nil {
                LocalFolderMenuItems(tab: current, browser: browser) {
                    folderName = ""
                    folderFor = current
                }
            }
            Divider()
            let count = browser.closable(in: browser.selected.spaceID).count
            if !current.isPrivate, !browser.unloadable(in: current.spaceID).isEmpty {
                Button("Unload Other Tabs", systemImage: "moon.zzz") { browser.unloadOthers(in: browser.selected.spaceID) }
            }
            if count > 1 {
                Button("Close All \(count) Tabs", systemImage: "xmark.square", role: .destructive) { onCloseAll() }
            }
            // A Zen folder's tab only unloads, its card staying in the folder.
            Button(current.fromZenFolder ? "Unload Tab" : "Close Tab", systemImage: current.fromZenFolder ? "moon.zzz" : "xmark",
                   role: current.fromZenFolder ? nil : .destructive) { browser.close(browser.selected) }
        } label: {
            if plus {
                Image(systemName: "plus").frame(width: 48, height: 48)
            } else {
                TabCountGlyph(count: browser.tabs(in: browser.selected.spaceID).count)
                    .frame(width: 48, height: 48)
            }
        } primaryAction: {
            if plus { onNewTab() } else { onShowTabs() }
        }
        .accessibilityLabel(plus ? "New Tab" : "Tabs")
        .accessibilityValue(plus ? "" : "\(browser.tabs(in: browser.selected.spaceID).count)")
        .accessibilityIdentifier(plus ? "newTab" : "tabs")
        .foregroundStyle(.primary)
    }

    private var folderEditor: ZenFolderEditor { ZenFolderEditor(account: account, browser: browser) }

    private func zenSpace(of tab: BrowserTab) -> ZenWorkspaces.Space? {
        guard !tab.isPrivate else { return nil }
        return account.zenWorkspaces?.spaces.first { $0.id == tab.spaceID }
    }

    /// Opens search for a tab in the current workspace, or in Private.
    private func newTab(private isPrivate: Bool) {
        FrameMeter.mark("new tab")
        let current = browser.selected
        if isPrivate {
            browser.space = BrowserModel.privateSpace
        } else if current.isPrivate {
            // A regular new tab from a private page goes to the default workspace, else this iPhone's tabs.
            browser.space = browser.defaultSpace
        }
        onNewTab()
    }

    /// Landscape: the workspace's tabs side by side, the selected one scrolled into view.
    private var tabStrip: some View {
        let tabs = browser.tabs(in: browser.selected.spaceID)
        // Tabs that fit share the strip; only more than that scroll.
        return ViewThatFits(in: .horizontal) {
            chips(tabs, stretch: true)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) { chips(tabs, stretch: false) }
                    .scrollIndicators(.hidden)
                    .onChange(of: browser.selectedID, initial: true) {
                        withAnimation(.snappy) { proxy.scrollTo(browser.selectedID, anchor: .center) }
                    }
            }
        }
        .frame(height: Self.stripHeight)
        // Without it, favicons scrolled past the capsule's ends stayed visible beside it.
        .clipShape(.capsule)
        .glassEffect(.regular, in: .capsule)
    }

    private func chips(_ tabs: [BrowserTab], stretch: Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(tabs) { tab in
                TabChip(tab: tab, selected: tab.id == browser.selectedID,
                        onSelect: { browser.select(tab) }, onClose: { browser.close(tab) }, stretch: stretch,
                        selection: stripSelection)
                    .id(tab.id)
            }
        }
        .padding(4)
        .animation(.snappy, value: browser.selectedID)
    }

    /// Back above forward in the camera column, one glass capsule as in the bar.
    private func railHistory(_ tab: BrowserTab) -> some View {
        VStack(spacing: 0) {
            if tab.canGoBack {
                historyButton("chevron.backward", items: tab.webView.backForwardList.backList.reversed(), tab: tab) {
                    browser.goBack()
                }
            }
            if tab.canGoForward {
                historyButton("chevron.forward", items: tab.webView.backForwardList.forwardList, tab: tab) {
                    browser.goForward()
                }
            }
        }
        .frame(width: 48)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    /// Back or forward; a long press lists the pages that way, nearest first, as in Safari.
    private func historyButton(_ symbol: String, items: [WKBackForwardListItem], tab: BrowserTab,
                               width: CGFloat = 44, action: @escaping () -> Void) -> some View {
        Menu {
            ForEach(items, id: \.self) { item in
                Button(item.title?.isEmpty == false ? item.title! : item.url.host() ?? item.url.absoluteString) {
                    tab.webView.go(to: item)
                }
            }
        } label: {
            Image(systemName: symbol).frame(width: width, height: 48)
        } primaryAction: {
            action()
        }
        .foregroundStyle(.primary)
    }

    private func iconButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 44, height: 48)
        }
        .foregroundStyle(.primary)
    }

    // MARK: - Gestures

    /// Up from anywhere on the bar goes to the tab overview; sideways switches tabs, but only from the
    /// address field. The axis is fixed by the first movement.
    private var liftGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { value in
                if dragAxis == nil, !dragIgnored {
                    let sideways = abs(value.translation.width) > abs(value.translation.height)
                    // While a swipe lands its capsule has already left, and the next flick still counts.
                    if sideways, swipeX == 0, !addressFrame.contains(value.startLocation) {
                        dragIgnored = true
                    } else if !sideways, landscape {
                        // A bar at the top has nowhere to lift the page to; the tabs button opens the deck.
                        dragIgnored = true
                    } else {
                        dragAxis = sideways ? .horizontal : .vertical
                    }
                }
                guard !dragIgnored else { return }
                if dragAxis == .horizontal {
                    onSwipe(value.translation.width)
                } else {
                    onLift(value.translation, value.startLocation)
                }
            }
            .onEnded { value in
                defer { dragAxis = nil; dragIgnored = false }
                guard !dragIgnored else { return }
                if dragAxis == .horizontal {
                    onSwipeEnd(value.translation.width, value.predictedEndTranslation.width)
                } else {
                    onLiftEnd(value.translation, value.predictedEndTranslation)
                }
            }
    }

    /// Reload springs back after 450 ms. New Tab waits for the page to return, so the sheet's screen
    /// snapshot has no row.
    private func settlePull(_ action: BrowserTab.PullAction) {
        let tab = browser.selected
        let settleID = pullSettle?.id
        pullSettle?.applied = true
        if action == .reload { tab.reload() }
        Task {
            // A private page flies live: its picture would outlast the private cover once the close leaves the private space.
            async let image = action == .close && !tab.isPrivate ? tab.pageSnapshot() : nil
            // The pop shows first; the bar's progress line tracks the reload itself.
            try? await Task.sleep(for: .milliseconds(action == .reload ? 450 : 200))
            guard pullSettle?.id == settleID else { return }
            if action == .close {
                // Starts slowly, so the closing page is seen lifting off; a spring covered most of the way at once.
                let fly = Animation.easeIn(duration: 0.25)
                let image = await image
                // A newer pull, let go or still under the finger, wins; the page then follows it.
                guard pullSettle?.id == settleID else { return }
                guard tab.pull == nil else { pullSettle = nil; return }
                guard let image, browser.selected === tab else {
                    // No picture: the live page flies, and the deck under it shows until the close.
                    withAnimation(fly, completionCriteria: .logicallyComplete) { pullSettle?.drop = -pageHeight } completion: {
                        if pullSettle?.id == settleID, browser.selected === tab { browser.close(tab) }
                        if pullSettle?.id == settleID { pullSettle = nil }
                    }
                    return
                }
                // The next tab takes the page at once; the closed one's picture flies off above it.
                let closing = ClosingPage(image: image, drop: pullSettle?.drop ?? 0)
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) {
                    closingPage = closing
                    pullSettle = nil
                    // As the tabs menu's Close Tab does.
                    browser.close(tab)
                }
                withAnimation(fly, completionCriteria: .logicallyComplete) { closingPage?.drop = -pageHeight } completion: {
                    if closingPage?.id == closing.id { closingPage = nil }
                }
                return
            }
            withAnimation(.snappy(duration: 0.3), completionCriteria: .logicallyComplete) { pullSettle?.drop = 0 } completion: {
                if pullSettle?.id == settleID { pullSettle = nil }
                // As the bar's New Tab button does, once the row has gone.
                if action == .newTab { onNewTab() }
            }
        }
    }

    /// Counts as a toggle: in landscape the page's top inset follows the bar and shifts the scroll
    /// position, which must not collapse it straight back.
    private func expand() {
        settleTimer.task?.cancel()
        withAnimation(Self.settleSpring) { collapse = 0 }
        guard collapsed else { return }
        collapseToggled = .now
        collapsed = false
    }

    /// The finger lifted: settle once the page has stopped too.
    private func fingerChanged() {
        guard !browser.selected.isTouching, collapse > 0, collapse < 1 else { return }
        scheduleSettle()
    }

    private func scheduleSettle() {
        settleTimer.task?.cancel()
        settleTimer.task = Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, !browser.selected.isTouching else { return }
            settle(at: collapse > 0.5 ? 1 : 0)
        }
    }

    /// Scroll distance over which the bar goes from full to pill. A slow scroll collapses it gradually,
    /// a quick one at once but animated, as in Safari.
    private static let collapseDistance: CGFloat = 60
    private static let settleSpring = Animation.spring(response: 0.32, dampingFraction: 0.9)

    /// The bar follows the scroll both ways; once the page stops, it settles at the nearer end.
    private func handleScroll(from old: CGFloat, to new: CGFloat) {
        // The guard skips the inset's own shift, which has no finger or fling. Skipping a quick flick up left
        // the bar collapsed, and WebKit hid dtf.ru's header at the top.
        let tab = browser.selected
        let userScroll = tab.isTouching || tab.existingWebView?.scrollView.isDecelerating == true
        guard collapseOnScroll, userScroll || Date.now.timeIntervalSince(collapseToggled) > 0.4 else { return }
        // At the end the bar's own inset moves the offset, and following it flipped the bar back and forth.
        guard !browser.selected.scrolledToEnd else { return }
        guard new > 0 else {
            if collapse > 0 { settle(at: 0) }
            return
        }
        let next = min(max(collapse + (new - old) / Self.collapseDistance, 0), 1)
        // A flick covers the whole distance in a frame or two: animate such a jump instead of snapping.
        if abs(next - collapse) > 0.15 {
            withAnimation(Self.settleSpring) { collapse = next }
        } else if next != collapse {
            collapse = next
        }
        // While the finger is down the bar just follows; settling waits for it to lift.
        if browser.selected.isTouching { settleTimer.task?.cancel() } else { scheduleSettle() }
    }

    private func settle(at target: CGFloat) {
        settleTimer.task?.cancel()
        withAnimation(Self.settleSpring) { collapse = target }
        let settled = target == 1
        guard settled != collapsed else { return }
        // The page's inset follows and shifts the scroll position; that shift is not the user scrolling.
        collapseToggled = .now
        withAnimation(.snappy) { collapsed = settled }
    }
}

/// Restarted on every scroll step; as plain @State each restart counted as a change to the page view.
@MainActor private final class SettleTimer {
    var task: Task<Void, Never>?
}

/// Holds every opened tab's WKWebView and shows the selected one. The views stay attached while their
/// tab exists, only hidden, so returning to a tab doesn't make WebKit rebuild its page.
private struct WebHost: UIViewRepresentable {
    let browser: BrowserModel
    let inFront: Bool
    let insets: UIEdgeInsets
    let viewport: (min: UIEdgeInsets, max: UIEdgeInsets)

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .white
        return view
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor final class Coordinator {
        let insets = InsetAnimator()
        private var pending: (view: ObjectIdentifier, task: Task<Void, Never>)?

        /// Shows a page selected behind the deck once the deck is likely still.
        func showSoon(_ webView: WKWebView) {
            guard pending?.view != ObjectIdentifier(webView) else { return }
            cancelShow()
            let task = Task { [weak self, weak webView] in
                try? await Task.sleep(for: .milliseconds(700))
                guard !Task.isCancelled else { return }
                self?.pending = nil
                guard let webView, webView.superview != nil, webView.isHidden else { return }
                FrameMeter.mark("web view shown \(webView.url?.host() ?? "-")")
                webView.isHidden = false
            }
            pending = (ObjectIdentifier(webView), task)
        }

        func cancelShow() {
            pending?.task.cancel()
            pending = nil
        }

        /// WebKit treats a hidden page in the window as visible: timers run, and each app return waits on it.
        /// After a minute it leaves the window; the page stays loaded.
        private var detaching: [ObjectIdentifier: Task<Void, Never>] = [:]
        private static let detachAfter: Duration = .seconds(60)

        func detachLater(_ webView: WKWebView) {
            let id = ObjectIdentifier(webView)
            guard detaching[id] == nil else { return }
            detaching[id] = Task { [weak self, weak webView] in
                while true {
                    try? await Task.sleep(for: Self.detachAfter)
                    guard !Task.isCancelled, self != nil else { return }
                    guard let page = webView, page.isHidden else { break }
                    // Hidden, a page may lose its sound; one still playing stays until it stops.
                    let playing = await page.requestMediaPlaybackState() == .playing
                    // A coordinator SwiftUI replaced no longer owns the container.
                    guard !Task.isCancelled, self != nil else { return }
                    if playing { continue }
                    if page.isHidden { page.removeFromSuperview() }
                    break
                }
                self?.detaching[id] = nil
            }
        }

        func keep(_ webView: WKWebView) {
            detaching.removeValue(forKey: ObjectIdentifier(webView))?.cancel()
        }

        /// A web view taken out another way, as a closed tab's, leaves no timer whose key a new one could reuse.
        func forgetAbsent(from container: UIView) {
            let present = Set(container.subviews.map(ObjectIdentifier.init))
            for id in detaching.keys where !present.contains(id) { detaching.removeValue(forKey: id)?.cancel() }
        }
    }

    func updateUIView(_ container: UIView, context: Context) {
        let selected = browser.selected.webView
        container.backgroundColor = browser.selected.pageBackground ?? .white
        // Under the lock, said to UIKit too: a web page's elements come from its own process, past SwiftUI's hiding.
        container.accessibilityElementsHidden = browser.selected.isPrivate && browser.privateLocked
        let live = Set(browser.tabs.compactMap { $0.existingWebView.map(ObjectIdentifier.init) })
        for case let webView as WKWebView in container.subviews where !live.contains(ObjectIdentifier(webView)) {
            webView.removeFromSuperview()
        }
        context.coordinator.forgetAbsent(from: container)
        if selected.superview !== container {
            selected.frame = container.bounds
            selected.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            selected.isHidden = true
            container.addSubview(selected)
        }
        for case let webView as PageWebView in container.subviews {
            // Behind the deck a newly selected page is shown a moment later: at once, as after closing the
            // selected tab, WebKit's work stalled the deck's animation.
            let shows = webView === selected && (inFront || !webView.isHidden)
            if shows, webView.isHidden { FrameMeter.mark("web view shown \(webView.url?.host() ?? "-")") }
            webView.isHidden = !shows
            // The selected page stays in the window behind the deck, ready to show.
            if webView === selected { context.coordinator.keep(webView) } else { context.coordinator.detachLater(webView) }
            if webView.minimumViewportInset != viewport.min || webView.maximumViewportInset != viewport.max {
                webView.setMinimumViewportInset(viewport.min, maximumViewportInset: viewport.max)
            }
            // Not every step of a bar collapse: a hidden page gets its final insets when it is shown.
            if webView !== selected, webView.obscuredContentInsets.top != insets.top { webView.setBarInsets(insets) }
        }
        if !inFront, selected.isHidden { context.coordinator.showSoon(selected) } else { context.coordinator.cancelShow() }
        context.coordinator.insets.move(selected, to: insets)
    }
}

/// Steps the page's insets frame by frame when the bar collapses or expands. Set at once, WebKit
/// re-lays out fixed footers in one jump while the pill is still moving.
final class InsetAnimator {
    private var link: CADisplayLink?
    private weak var webView: PageWebView?
    private var from = UIEdgeInsets.zero
    private var to = UIEdgeInsets.zero
    private var start: CFTimeInterval = 0
    private static let duration: CFTimeInterval = 0.3

    func move(_ webView: PageWebView, to insets: UIEdgeInsets) {
        guard insets != to || self.webView !== webView else { return }
        let current = webView.obscuredContentInsets
        // Only the bottom changes with the bar; a new tab or rotation takes the insets at once.
        // A step of a scroll that the bar follows goes in at once; easing it would trail the bar.
        // Growing during a scroll too: a flick reached the top before the eased inset, and dtf.ru's header vanished.
        let scrolling = webView.scrollView.isTracking || webView.scrollView.isDecelerating
        guard self.webView === webView, current.top == insets.top, current != .zero,
              !(scrolling && insets.bottom > current.bottom),
              link != nil || abs(insets.bottom - current.bottom) > 12 else {
            link?.invalidate()
            link = nil
            self.webView = webView
            to = insets
            webView.setBarInsets(insets)
            return
        }
        from = current
        to = insets
        start = CACurrentMediaTime()
        if link == nil {
            let link = CADisplayLink(target: self, selector: #selector(step))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    @objc private func step(_ link: CADisplayLink) {
        guard let webView else { link.invalidate(); self.link = nil; return }
        let t = min(1, (CACurrentMediaTime() - start) / Self.duration)
        let eased = 1 - pow(1 - t, 3)
        var insets = to
        insets.bottom = (from.bottom + (to.bottom - from.bottom) * eased).rounded()
        webView.setBarInsets(insets)
        if t >= 1 {
            link.invalidate()
            self.link = nil
        }
    }
}

/// Marks a private tab in the bar and the search field; a tint alone looks the same as the dark theme.
/// Outline eyes glancing down-left: the "eyes" symbol has solid whites and reads as the emoji.
struct PrivateMark: View {
    var body: some View {
        HStack(spacing: 1) {
            eye
            eye
        }
        // A concrete colour: the hierarchical `.primary` dims solid fills on glass (the pupils went grey).
        .foregroundStyle(Color(uiColor: .label))
        .accessibilityElement()
        .accessibilityLabel("Private")
    }

    private var eye: some View {
        ZStack(alignment: .bottomLeading) {
            Ellipse().stroke(lineWidth: 1.6)
            Circle().frame(width: 4.5, height: 4.5).offset(x: 2, y: -2.4)
        }
        .frame(width: 10, height: 14)
    }
}

/// A thin line along the bottom of the address field, filling with the page's loading progress and
/// fading out once it finishes.
struct LoadingLine: View {
    let tab: BrowserTab

    var body: some View {
        GeometryReader { geo in
            Capsule()
                // The chosen accent; Color.accentColor reads the asset catalog and stayed blue.
                .fill(.tint)
                .frame(width: geo.size.width * tab.estimatedProgress, height: 3)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .clipShape(.capsule)
        .opacity(tab.isLoading ? 1 : 0)
        .animation(.easeOut(duration: 0.25), value: tab.estimatedProgress, tab: tab.id)
        .animation(.easeOut(duration: 0.3), value: tab.isLoading, tab: tab.id)
        .allowsHitTesting(false)
    }
}

extension View {
    /// A new tab's controls show at once: changed inside a card's grow, the old page's eased out over them.
    func instantOnChange(of id: UUID) -> some View {
        transaction(value: id) { $0.animation = nil }
    }

    /// `animation(_:value:)` for a tab's own state, off when the tab itself changes: a plain one overrode
    /// `instantOnChange` and kept the old page's back arrows through the grow.
    func animation(_ animation: Animation, value: some Equatable, tab: UUID) -> some View {
        modifier(TabAnimation(animation: animation, value: value, tab: tab))
    }
}

private struct TabAnimation<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    let tab: UUID
    @State private var shown: UUID?

    func body(content: Content) -> some View {
        content
            .animation(shown == nil || shown == tab ? animation : nil, value: value)
            .onChange(of: tab, initial: true) { shown = tab }
    }
}

/// Which settings the deck's button opened: all of them, or straight on Workspaces.
enum SettingsSheet: Identifiable {
    case main, workspaces
    var id: Self { self }
}
