import MozillaAppServices
import SwiftUI

/// The search sheet before anything is typed, like Safari's start page: the workspace's Zen essentials
/// and pinned tabs, bookmarks, the newest tabs from Zen and recent history. A private tab shows no history.
struct StartPage: View {
    /// The workspace whose pins are shown; `BrowserModel.privateSpace` for a private tab.
    let spaceID: String?
    /// The sheet's cue to grow: the content was pulled up past its top.
    let onPullUp: () -> Void
    let onOpen: (URL) -> Void
    let onOpenPin: (LocalPin) -> Void
    /// A Zen essential, with its tile's frame: back to its tab if one is open, else opened and tied to it.
    let onOpenTile: (String, URL, CGRect) -> Void
    /// One of the page's own sheets is up, or has gone.
    let onCovered: ((Bool) -> Void)?
    /// A whole page has room for frequent sites beside Zen's pins.
    let fillsPage: Bool
    /// Where a copy is drawn scrolled to. The live page reports each move, and whether it has come to rest.
    let offset: CGFloat
    let onScrolled: ((CGFloat, _ resting: Bool) -> Void)?
    /// A card's or transition's copy: drawn at `offset`, not scrollable.
    let isCopy: Bool
    /// The live page under a transition: a glide stops where it is, so the copy over it matches.
    let isCovered: Bool
    @State private var position = ScrollPosition()
    @State private var scrolled = ScrolledBy()
    private var isPrivate: Bool { spaceID == BrowserModel.privateSpace }
    @Environment(AccountService.self) private var account
    @Environment(BrowserModel.self) private var browser
    /// The last history read, so the next opening of the sheet draws it at once.
    private static var cache: (deletions: Int, topSites: [HistoryStore.Entry], recent: [HistoryStore.Entry])?
    /// Nil once anything was deleted since: a cleared page must not show again.
    private static var validCache: (deletions: Int, topSites: [HistoryStore.Entry], recent: [HistoryStore.Entry])? {
        cache?.deletions == HistoryDeletions.shared.count ? cache : nil
    }
    @State private var topSites = Self.validCache?.topSites ?? []
    @State private var recent = Self.validCache?.recent ?? []
    @State private var loaded = Self.validCache != nil
    @State private var showSignIn = false
    @AppStorage(SettingsKey.signInCardHidden) private var signInCardHidden = false
    @AppStorage(SettingsKey.startPageBookmarks) private var showsBookmarks = true
    @AppStorage(SettingsKey.startPageFrequent) private var showsFrequent = true
    @AppStorage(SettingsKey.startPageRecent) private var showsRecent = true
    @State private var showsAllBookmarks = false
    @State private var editsRows = false

    init(spaceID: String?, onPullUp: @escaping () -> Void, onOpen: @escaping (URL) -> Void,
         onOpenPin: @escaping (LocalPin) -> Void, onOpenTile: @escaping (String, URL, CGRect) -> Void,
         onCovered: ((Bool) -> Void)? = nil, fillsPage: Bool = false, offset: CGFloat = 0,
         onScrolled: ((CGFloat, Bool) -> Void)? = nil, isCopy: Bool = false, isCovered: Bool = false) {
        self.spaceID = spaceID
        self.onPullUp = onPullUp
        self.onOpen = onOpen
        self.onOpenPin = onOpenPin
        self.onOpenTile = onOpenTile
        self.onCovered = onCovered
        self.fillsPage = fillsPage
        self.offset = offset
        self.onScrolled = onScrolled
        self.isCopy = isCopy
        self.isCovered = isCovered
    }

    /// Shown until there is history or Zen pins, as Safari starts with a few popular sites.
    private static let starterSites = [
        "https://www.google.com", "https://www.youtube.com", "https://en.wikipedia.org",
        "https://github.com", "https://www.reddit.com",
    ].compactMap(URL.init(string:))

    var body: some View {
        scrolling
        .onChange(of: showSignIn || showsAllBookmarks || editsRows) { onCovered?($1) }
        .sheet(isPresented: $showSignIn) { SignInView() }
        .sheet(isPresented: $showsAllBookmarks) {
            NavigationStack {
                BookmarksView { url in
                    showsAllBookmarks = false
                    onOpen(url)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { showsAllBookmarks = false }
                    }
                }
            }
        }
        .sheet(isPresented: $editsRows) {
            NavigationStack {
                Form {
                    Section {
                        StartPageRowToggles()
                    } footer: {
                        Text("Bookmarks shows the Mobile Bookmarks folder, where Fir saves new ones.")
                    }
                }
                .navigationTitle("Start Page")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { editsRows = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .task(id: HistorySource(spaceID: spaceID, deletions: HistoryDeletions.shared.count)) {
            guard !isPrivate else { return loaded = true }
            let deletions = HistoryDeletions.shared.count
            let (sites, visited) = await Task.detached(priority: .userInitiated) {
                let recent = (HistoryStore.shared?.recent(limit: 40) ?? []).filter { !$0.title.isEmpty }
                return (HistoryStore.shared?.topSites() ?? [], Array(recent.prefix(6)))
            }.value
            // Read before a deletion, it would bring the deleted pages back.
            guard !Task.isCancelled else { return }
            (topSites, recent, loaded) = (sites, visited, true)
            Self.cache = (deletions, sites, visited)
        }
    }

    private struct HistorySource: Equatable {
        let spaceID: String?
        let deletions: Int
    }

    @ViewBuilder private var scrolling: some View {
        if isCopy {
            // Shifted, not scrolled: a ScrollView dropped a position set before its first layout.
            // Unclipped, so it shows under the status bar as the page does; the card clips it.
            Color.clear.overlay(alignment: .top) {
                content
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: -offset)
            }
        } else {
            ScrollView { content }
                .scrollIndicators(.hidden)
                // The keyboard stays while scrolling.
                .scrollDismissesKeyboard(.never)
                // Any pull up once past the top, not only the first: back at the low height the list stays scrolled.
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: {
                    if $1 > $0, $1 > 40 { onPullUp() }
                    scrolled.y = $1
                    onScrolled?($1, false)
                }
                // A new page starts at the top; its cards must not show another place.
                .onAppear { onScrolled?(0, true) }
                .onScrollPhaseChange { _, phase, context in
                    guard phase == .idle else { return }
                    onScrolled?(context.geometry.contentOffset.y + context.geometry.contentInsets.top, true)
                }
                .scrollPosition($position)
                .onChange(of: isCovered) { if isCovered { position.scrollTo(y: scrolled.y) } }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 28) {
            if isFirstRun { welcome }
            if loaded, !isPrivate, !account.isSignedIn, !signInCardHidden { signInCard }
            if let zen = account.zenWorkspaces {
                let space = zen.spaces.first { $0.id == spaceID }
                let essentials = zen.essentials(in: space)
                if !essentials.isEmpty {
                    section("Essentials") {
                        PinGrid(urls: essentials.map { ($0.id, $0.url) },
                                removeTitle: { _ in String(localized: "Remove from Essentials") },
                                // A private tab opens it privately rather than jump to the ordinary tab.
                                onOpenTile: isPrivate ? nil : onOpenTile, onOpen: onOpen)
                    }
                }
                if let space { pinned(space) }
            }
            if spaceID == nil { localPins }
            // The newest ten: Fir adds at the folder's end.
            let favorites = Bookmarks.shared.favorites.suffix(10)
            if showsBookmarks, !favorites.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Bookmarks").font(.title3.bold())
                        Spacer()
                        Button("Show All") { showsAllBookmarks = true }
                            .font(.subheadline)
                    }
                    PinGrid(urls: favorites.map { ($0.id, $0.url) },
                            removeTitle: { _ in String(localized: "Remove Bookmark") },
                            removeSymbol: "bookmark.slash",
                            onRemove: { id in Task { await Bookmarks.shared.delete([id]) } },
                            onOpen: onOpen)
                }
            }
            if showsFrequent, account.zenWorkspaces == nil || fillsPage, !frequent.isEmpty {
                section("Frequently Visited") {
                    PinGrid(urls: frequent, onOpen: onOpen)
                }
            }
            if isPrivate {
                Label("Private Browsing: pages you open here aren't saved.", systemImage: "eyes")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                if let device = latestDevice {
                    section("From \(NewTabView.shortName(device.clientName))") {
                        rows(
                            device.remoteTabs.sorted { $0.lastUsed > $1.lastUsed }.prefix(4).compactMap { tab in
                                tab.urlHistory.first.flatMap(URL.init(string:)).map { (tab.title, $0) }
                            }, onSelect: onOpen)
                    }
                }
                if showsRecent, !recent.isEmpty {
                    section("Recently Visited") {
                        rows(recent.map { ($0.title, $0.url) }, onSelect: onOpen)
                    }
                }
            }
            // Always shown: with every row hidden, it is the way back.
            Button("Edit") { editsRows = true }
                .buttonStyle(.glass)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 80)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// This iPhone's pins, listed as a workspace's are. Opening one goes to its tab if it is still open.
    @ViewBuilder private var localPins: some View {
        let pins = browser.localPins
        if !pins.isEmpty {
            section("Pinned") {
                rows(pins.map { ($0.title, $0.url) }, unpin: { browser.unpin(pins[$0].id) }) { url in
                    if let pin = pins.first(where: { $0.url == url }) { onOpenPin(pin) }
                }
            }
        }
    }

    /// The workspace's pinned tabs as Zen's sidebar lists them: loose ones first, then each folder.
    @ViewBuilder private func pinned(_ space: ZenWorkspaces.Space) -> some View {
        let loose = space.tabs.compactMap { tab in tab.url.map { (tab.title, $0) } }
        if !loose.isEmpty {
            let ids = space.tabs.filter { $0.url != nil }.map(\.id)
            section("Pinned") { rows(loose, unpin: { index in Task { if !(await account.removeFromZen(ids[index])) { ActionFeedback.failed() } } }, onSelect: onOpen) }
        }
        ForEach(space.folders) { folder in
            let tabs = folder.tabs.compactMap { tab in tab.url.map { (tab.title, $0) } }
            if !tabs.isEmpty {
                section(Text(verbatim: folder.name)) { rows(tabs, onSelect: onOpen) }
            }
        }
    }

    /// Without Zen, the most visited sites (not in a private tab); popular ones before any history.
    private var frequent: [(id: String, url: URL?)] {
        guard !isPrivate else { return [] }
        let sites = topSites.isEmpty && loaded ? Self.starterSites : topSites.map(\.url)
        return sites.map { ($0.absoluteString, $0) }
    }

    /// Nothing of the user's yet: no history and nothing synced.
    private var isFirstRun: Bool {
        loaded && !isPrivate && recent.isEmpty && !account.isSignedIn
    }

    private var welcome: some View {
        HStack(spacing: 14) {
            SprigMark()
                .frame(width: 32, height: 32)
                .padding(12)
                .background(Palette.field, in: .rect(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Welcome to Fir").font(.brandHeading(.title2))
                Text("Search or type an address below.").foregroundStyle(.secondary)
            }
        }
    }

    /// Stays until the account is connected or the card is hidden; Settings still offers sign-in after that.
    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Bring your Zen browser along", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline)
                Spacer()
                Button("Hide", systemImage: "xmark") {
                    withAnimation(.snappy) { signInCardHidden = true }
                }
                .labelStyle(.iconOnly)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            }
            Text(
                "Sign in with your Mozilla account to see your workspaces, pinned sites, open tabs and history from Zen."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Button("Sign In") { showSignIn = true }
                .buttonStyle(.glassProminent)
                .modifier(ProminentLabel())
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
    }

    /// The device used most recently, so the start page offers what you just left on the Mac.
    private var latestDevice: ClientRemoteTabs? {
        account.recentClients.filter { !$0.remoteTabs.isEmpty }.max {
            $0.lastModified < $1.lastModified
        }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        section(Text(title), content: content)
    }

    private func section(_ title: Text, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section headings are list text, so SF; the brand face is for a screen's large heading.
            title.font(.title3.bold())
            content()
        }
    }

    /// `unpin`, for pinned tabs, lets a long press unpin a row.
    private func rows(_ items: [(title: String, url: URL)], unpin: ((Int) -> Void)? = nil,
                      onSelect: @escaping (URL) -> Void) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider().padding(.leading, 56) }
                Button {
                    onSelect(item.url)
                } label: {
                    HStack(spacing: 12) {
                        SiteIcon(host: item.url.host(), size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title.isEmpty ? (item.url.host() ?? item.url.absoluteString) : item.title)
                                .lineLimit(1)
                            Text(item.url.host() ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(.rect)
                }
                .foregroundStyle(.primary)
                .contextMenu {
                    Button("Copy Link", systemImage: "link") { ActionFeedback.copy(item.url) }
                    if let unpin {
                        Button("Unpin", systemImage: "pin.slash", role: .destructive) { unpin(index) }
                    }
                }
            }
        }
        .background(
            Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
    }
}

/// What a tab without a page shows: the sprig, with search in its sheet, or the start page itself.
/// Cards and transitions get the start page laid out at screen size and scaled, so they match the page.
struct BlankTab: View {
    let spaceID: String?
    /// The open tab, given only where it can be used; cards and transitions just show it.
    var tab: BrowserTab? = nil
    /// The page's chrome and cutouts, as the web page gets them; cards use the window's safe area.
    var insets: EdgeInsets? = nil
    /// A copy's scroll position: the tab's, so it shows the same place.
    var offset: CGFloat = 0
    var isCovered = false
    @AppStorage(SettingsKey.newTabStyle) private var style = NewTabStyle.sheet
    @Environment(BrowserModel.self) private var browser

    var body: some View {
        if style == .page {
            GeometryReader { geo in
                let window = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow
                let full = window?.bounds.size ?? geo.size
                // Fills its card as a page's snapshot does, by width or height: by width alone, a card on its side
                // showed more than the landing page, which jumped.
                let scale = min(1, max(geo.size.width / full.width, geo.size.height / full.height))
                let safe = window?.safeAreaInsets ?? .zero
                let padding = insets ?? EdgeInsets(top: safe.top, leading: safe.left, bottom: 0, trailing: safe.right)
                StartPage(spaceID: spaceID, onPullUp: {}, onOpen: { tab?.load($0) },
                          onOpenPin: { pin in
                              guard !browser.switchBack(to: browser.tab(for: pin), leaving: tab) else { return }
                              browser.open(pin, replacing: tab)
                          },
                          onOpenTile: { id, url, frame in
                              guard !browser.switchBack(to: browser.tab(forTile: id), leaving: tab, from: frame), let tab else { return }
                              tab.load(url)
                              browser.tie(tab, toTile: id)
                          }, fillsPage: true,
                          offset: offset, onScrolled: tab.map { tab in { y, resting in
                              tab.liveStartPageOffset = y
                              if resting { tab.startPageOffset = y }
                          } },
                          isCopy: tab == nil, isCovered: isCovered)
                    .safeAreaPadding(tab == nil ? EdgeInsets() : padding)
                    // A copy gets plain padding: through the safe area its content jumped as it moved under the status bar.
                    .padding(tab == nil ? padding : EdgeInsets())
                    .frame(width: full.width, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                    .clipped()
                    .allowsHitTesting(tab != nil)
            }
            .ignoresSafeArea(edges: tab == nil ? [] : .all)
            // As in the search sheet: its cards are drawn for a grouped background.
            .background(Color(.systemGroupedBackground))
        } else {
            EmptyTab(swaysOnTap: tab != nil)
        }
    }
}

/// What a tab without a page shows, and its deck card: just the icon's sprig, since the search sheet has
/// the start page. Sized by width from the top, like a snapshot, so card and page match mid-transition.
struct EmptyTab: View {
    /// The open tab only: a deck card's tap opens the tab instead.
    var swaysOnTap = false
    @State private var taps = 0

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width * 0.16
            SprigMark()
                .frame(width: side, height: side)
                // A twig flicked at its tip: swings, overshoots back and settles, pivoting on the stem's base.
                .keyframeAnimator(initialValue: 0.0, trigger: taps) { sprig, angle in
                    sprig.rotationEffect(.degrees(angle), anchor: .bottomLeading)
                } keyframes: { _ in
                    SpringKeyframe(-14, duration: 0.18)
                    SpringKeyframe(9, duration: 0.28)
                    SpringKeyframe(-4, duration: 0.28)
                    SpringKeyframe(0, duration: 0.4)
                }
                .padding(24)
                .contentShape(.rect)
                .onTapGesture { taps += 1 }
                .allowsHitTesting(swaysOnTap)
                .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: taps)
                .position(x: geo.size.width / 2, y: min(geo.size.width * 0.95, pageHeight(geo.size.width) * 0.44))
        }
        .background(Color(.systemGroupedBackground))
    }
}

extension EmptyTab {
    /// Page height at this width, from the screen's shape: cards, cut by width, then place the sprig as the
    /// page does. Width alone put it low on short screens.
    fileprivate func pageHeight(_ width: CGFloat) -> CGFloat {
        let screen = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow?.bounds.size ?? .zero
        return screen.width > 0 ? width * screen.height / screen.width : .infinity
    }
}

/// The live scroll offset, kept off SwiftUI's books: a state change on every scrolled point redrew the page.
private final class ScrolledBy {
    var y: CGFloat = 0
}

/// The start page's optional rows, switched from Settings > Tabs and the start page's Edit sheet.
struct StartPageRowToggles: View {
    @AppStorage(SettingsKey.startPageBookmarks) private var bookmarks = true
    @AppStorage(SettingsKey.startPageFrequent) private var frequent = true
    @AppStorage(SettingsKey.startPageRecent) private var recent = true

    var body: some View {
        Group {
            Toggle("Bookmarks", isOn: $bookmarks)
            Toggle("Frequently Visited", isOn: $frequent)
            Toggle("Recently Visited", isOn: $recent)
        }
        .toggleStyle(AccentSwitch())
    }
}
