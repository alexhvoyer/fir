import SwiftUI

/// Where the deck stands and how far a card is lifted. Observed, not view state: only the cards read it on each step
/// of a drag, while as state it rebuilt the bars, the pins and the backdrop too.
@Observable @MainActor private final class DeckScroll {
    /// Fractional index of the card at the center of the screen.
    var progress: CGFloat = 0 {
        didSet {
            let nearest = Int(progress.rounded())
            if nearest != self.nearest { self.nearest = nearest }
        }
    }
    /// The whole index, for what changes only with the front card.
    private(set) var nearest = 0
    var lift: CGFloat = 0
}

/// Tab overview: an overlapping card deck (classic iOS app switcher style) of one workspace's tabs, or
/// a grid of them.
/// A switcher at the bottom flips between this iPhone's own tabs and each synced Zen workspace.
struct TabSwitcherView: View {
    @Environment(BrowserModel.self) private var browser
    @Environment(AccountService.self) private var account
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isLandscape) private var landscape
    @Environment(\.isPadToolbar) private var padToolbar
    @Environment(\.isBarOnTop) private var barOnTop
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tab whose page is layered on top; its card stays hidden so it isn't drawn twice.
    let hiddenTab: BrowserTab.ID?
    /// The later neighbour drawn over the page as it shrinks, so it isn't drawn twice either.
    var coveredTabs: Set<BrowserTab.ID> = []
    /// Reports each card's on-screen frame so the page can grow out of it.
    let onCardFrame: (BrowserTab.ID, CGRect) -> Void
    let onOpen: () -> Void
    /// Opens the page growing out of this frame rather than out of a card.
    let onOpenFrom: (CGRect) -> Void
    let onNewTab: () -> Void
    let onSettings: () -> Void
    /// Settings opened on Workspaces, from a long press on the settings button.
    var onEditWorkspaces: () -> Void = {}
    /// The camera column's width when the buttons go there instead of the bars; 0 for none.
    var railWidth: CGFloat = 0
    /// Full-width pages: cards run under the column too, its buttons over them; the bottom bar stays clear.
    var underColumn = false
    /// Settings zooms out of its button and back into it, as Safari's sheets do.
    let sheetSource: Namespace.ID
    /// A page is growing out of its card: the deck stays put, as in Safari, and centres on the
    /// selected tab only once the page covers it.
    var holdsPosition = false
    /// Bumped as a page starts back to the overview.
    var returns = 0
    /// Reports what the bottom bar shows, for the page's bar to turn into.
    var onBar: (OverviewBar) -> Void = { _ in }

    @State private var scroll = DeckScroll()
    @State private var dragOrigin: CGFloat?
    @State private var dragAxis: Axis?
    /// The card an up or down drag moves: the one under the finger, not only the front one.
    @State private var liftSlot: Int?
    /// A swiped card is still flying off: another drag would move its lift to a different card.
    @State private var closingCard = false
    /// Counts tabs opened by pulling their card down; each one taps, a plain tap on the card doesn't.
    @State private var pullOpens = 0
    /// A card swiped up past the point where letting go closes it: a double pulse, then the ticks stop.
    @State private var closeArmed = false
    /// Drops when a deck drag ends or the system takes it away.
    @GestureState private var deckTouched = false
    /// How far the finger went before its drag was let hold a card.
    @State private var dragSkipped = CGSize.zero
    /// How many tick spacings a card swiped up has travelled; each step is felt, so the swipe has texture.
    @State private var closeStep = 0
    private static let closeDistance: CGFloat = 120
    private static let tickSpacing: CGFloat = 6
    /// Another device's open tabs shown instead of a workspace; not a workspace, so not `browser.space`.
    @State private var device: String?
    /// The Zen folder laid out as separate cards; every other folder is a stack. The selected tab's opens.
    @State private var expandedFolder: String?
    /// A folder picked from the folders button, for the grid to scroll to.
    @State private var folderJump: FolderJump?
    /// The deck already sits on that folder: the layout change it caused must not move it again.
    @State private var jumpedFolder = false
    /// The folder whose deletion awaits a confirmation.
    @State private var deletingFolder: DeckFolder?
    /// The card a new Zen folder is being named for.
    @State private var folderFor: BrowserTab?
    @State private var folderName = ""
    @AppStorage(SettingsKey.tabLayout) private var tabLayout = TabLayout.deck
    // Read by the overview's order through the model; here so a change redraws the deck.
    @AppStorage(SettingsKey.tabOrder) private var tabOrder = TabOrder.created

    private static let localSpace = "local"

    var body: some View {
        GeometryReader { geo in
            let items = switcherItems
            // Never Private as the fallback: it put that page, or its Face ID, in place of the real one.
            // Private can be all there is for a moment, as on a sign-out.
            let selected = items.firstIndex { $0.id == selectionID } ?? min(1, items.count - 1)
            // Workspaces sit side by side, as in Safari: the switcher's drag slides them under the finger.
            SpacePager(index: scrub ?? CGFloat(selected), ids: items.map(\.id), width: geo.size.width,
                       bleed: carouselEdges.isEmpty ? 0 : max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing)) { id in
                // Wider than tall (an iPhone on its side, the open Duo) or a full iPad: the pins stand in a column.
                page(id, live: id == items[selected].id, wide: geo.size.width > geo.size.height || padToolbar)
            }
        }
        // A bar, as at the bottom: grid cells scrolling under Settings fade instead of showing through it.
        .safeAreaBar(edge: .top, spacing: Self.barGap) { topBar }

        .alert(deletingFolder.map { String(localized: "Delete \($0.name)?") } ?? String(localized: "Delete Folder?"), isPresented: Binding(
            get: { deletingFolder != nil }, set: { if !$0 { deletingFolder = nil } }
        ), presenting: deletingFolder) { folder in
            Button("Delete", role: .destructive) {
                let editor = ZenFolderEditor(account: account, browser: browser)
                if let local = folder.local {
                    editor.deleteLocalFolder(local)
                } else if let space = browser.space {
                    editor.deleteZenFolder(folder, in: space)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { folder in
            Text(folder.local == nil ? "Its tabs close in Zen on your computers too. Ones open here stay, outside the folder."
                 : "Its tabs close.")
        }
        .alert("New Folder", isPresented: Binding(get: { folderFor != nil }, set: { if !$0 { folderFor = nil } })) {
            TextField("Name", text: $folderName)
            Button("Create") {
                if let tab = folderFor {
                    ZenFolderEditor(account: account, browser: browser).newFolder(named: folderName, with: tab, in: zenSpace(of: tab))
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(ZenFolderEditor.newFolderNote(for: folderFor))
        }
        // A bar, not an inset: grid titles scrolling under it are blurred instead of read through the glass.
        .safeAreaBar(edge: .bottom) { bottomBar }
        // In the camera column, level with the bar. Not in the bar: outside its bounds the buttons took no taps.
        .overlay(alignment: .bottomTrailing) {
            if railWidth > 0 {
                VStack(spacing: 10) {
                    settingsButton
                    moreButton
                    newTabButton
                }
                .frame(width: 52)
                .offset(x: (underColumn ? -railWidth : railWidth) / 2 + 26)
            }
        }
        .background(backdrop)
        // Dark like Safari's private browsing, so it's never mistaken for regular tabs.
        .environment(\.colorScheme, browser.space == BrowserModel.privateSpace ? .dark : colorScheme)
        .onAppear { centerSelected() }
        // The page sits on top of the deck; keep its card centered so it shrinks onto it.
        .onChange(of: browser.selectedID) { if !holdsPosition { centerSelected() } }
        .onChange(of: holdsPosition) {
            guard !holdsPosition else { return }
            // A card pulled down to open, dropped back once the page covers the deck: at once, the page grew
            // from the card's old place.
            scroll.lift = 0
            centerSelected()
        }
        // Another workspace's deck arrives already in place; a closed card's neighbours slide over.
        .onChange(of: browser.space) {
            centerSelected(animated: false)
            if let folder = pendingFolder { pendingFolder = nil; showFolder(folder) }
        }
        .onChange(of: browser.spaceTabs.map(\.id)) { old, new in
            // A new tab growing out of the front card: the deck stays put under it, as for an old one.
            // On screen too: closing another card must not spring the deck back to the selected one.
            guard !holdsPosition, hiddenTab != nil else { return }
            centerSelected(animated: !Set(old).isDisjoint(with: new))
        }
        // A card joining or leaving a folder's stack moves slots: the deck follows the card it was on.
        .onChange(of: deckLayout.slot) { old, new in
            // A folder opened from the folders button has already placed the deck on it.
            if jumpedFolder {
                jumpedFolder = false
                return
            }
            // Under the page, Recently Used reorders without a new selection: the deck follows the selected card.
            if hiddenTab != nil {
                if !holdsPosition { centerSelected(animated: false) }
                return
            }
            // Only when a card joined or left a stack. A reorder keeps the count, and following the old
            // slot's card then landed on the wrong one.
            guard Set(old.values).count != Set(new.values).count else { return }
            let focused = Int(scroll.progress.rounded())
            // The lowest of a stack's cards: where the stack stood.
            guard let slot = old.filter({ $0.value == focused }).compactMap({ new[$0.key] }).min() else {
                scroll.progress = min(scroll.progress, CGFloat(max(0, deckLayout.count - 1)))
                return
            }
            withAnimation(moving(.smooth(duration: 0.35))) { scroll.progress = CGFloat(slot) }
        }
        // A workspace gone from the list (signed out, deleted) would leave an empty deck under no title.
        .onChange(of: switcherItems.map(\.id)) { _, ids in
            guard !ids.contains(selectionID) else { return }
            device = nil
            browser.space = browser.defaultSpace
        }
        // A page shrinks back onto its card, so the deck must show that tab's workspace then.
        .onChange(of: hiddenTab) {
            guard hiddenTab != nil else { return }
            device = nil
            browser.space = browser.selected.spaceID
            // Its folder opens under the page: a grid draws only a closed folder's front tab. Not while a page
            // grows out of a side card: the deck jumped to it at the tap. It centres once the page covers it.
            if !holdsPosition { centerSelected(animated: false) }
        }
    }

    /// The fractional switcher position while workspaces slide; nil at rest.
    @State private var scrub: CGFloat?
    /// VoiceOver can't swipe the deck, so side cards keep their menu actions for it.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Picked before the switcher committed its workspace: jumped to once that recentres the deck.
    @State private var pendingFolder: String?

    private var selectionID: String { device.map { Self.devicePrefix + $0 } ?? browser.space ?? Self.localSpace }

    /// The workspace on screen: the switcher shows its target at once but commits it only when its spring stops,
    /// a second or more later. Nil for another device's tabs.
    private var shownSpace: String?? {
        let id = scrub.flatMap { switcherItems.indices.contains(Int($0.rounded())) ? switcherItems[Int($0.rounded())].id : nil }
            ?? selectionID
        if id.hasPrefix(Self.devicePrefix) { return nil }
        return .some(id == Self.localSpace ? nil : id)
    }

    /// Commits the workspace on screen before acting on it, so an action never lands on the one being left.
    private func commitShownSpace() {
        if let scrub, switcherItems.indices.contains(Int(scrub.rounded())) {
            select(switcherItems[Int(scrub.rounded())].id)
        }
    }

    private func select(_ id: String) {
        // A switcher spring ending after a tap opened a page: under the page the overview shows that tab's workspace,
        // or it shrinks onto no card.
        // Committed already by a button: again, the spring's end undid the folder jump made since.
        guard hiddenTab == nil, id != selectionID else { return }
        if id.hasPrefix(Self.devicePrefix) {
            device = String(id.dropFirst(Self.devicePrefix.count))
        } else {
            device = nil
            browser.space = id == Self.localSpace ? nil : id
            // In the same update, so the live deck takes over from its preview without a jump.
            let layout = deckLayout
            scroll.progress = CGFloat(browser.selectedID.flatMap { layout.slot[$0] } ?? max(0, layout.count - 1))
        }
    }

    /// A switcher entry's page. Only the selected one is live; a neighbour sliding in is drawn as it will
    /// look, with its deck centred on its newest tab, as the live one will be.
    @ViewBuilder private func page(_ id: String, live: Bool, wide: Bool) -> some View {
        let zen = account.zenWorkspaces
        if id.hasPrefix(Self.devicePrefix) {
            if let client = account.recentClients.first(where: { Self.devicePrefix + $0.clientId == id }) {
                RemoteTabsPage(client: client, onOpen: open)
            }
        } else {
            let space: String? = id == Self.localSpace ? nil : id
            let tabs = browser.overviewTabs(in: space)
            // Tabs of a workspace Zen no longer reports (or not loaded yet) still show, without its pins.
            let current = zen?.spaces.first { $0.id == space }
            if space == BrowserModel.privateSpace, browser.privateLocked {
                PrivateLockedPage(asks: live).environment(\.colorScheme, .dark)
            } else if space == BrowserModel.privateSpace, tabs.isEmpty {
                PrivateEmptyPage().environment(\.colorScheme, .dark)
            } else if let zen, let current, tabs.isEmpty, !wide {
                ZenSpacePage(space: current, essentials: zen.essentials(in: current), onOpen: open, onOpenTile: openTile)
            } else {
                // Only with pins to show: an empty column must not hold the deck's tucked cards back.
                let pinsColumn = wide && current.map { !$0.tabs.isEmpty || !(zen?.essentials(in: $0).isEmpty ?? true) } == true
                VStack(spacing: 0) {
                    if let zen, let current {
                        ZenSpaceHeader(space: current, essentials: zen.essentials(in: current), onOpen: open, onOpenTile: openTile,
                                       pinsInRow: !wide)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        if pinsColumn, let zen, let current {
                            ZenSpacePins(space: current, essentials: zen.essentials(in: current), onOpen: open, onOpenTile: openTile,
                                         column: true)
                                .padding(.leading, 20)
                        }
                        Group {
                            if tabs.isEmpty, let current {
                                // A workspace without tabs: its pinned tabs and folders as lists, beside the column.
                                ScrollView {
                                    ZenSpaceSections(space: current, onOpen: open)
                                        .padding(.trailing, 20)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .scrollIndicators(.hidden)
                            } else if tabLayout == .grid {
                                TabGrid(tabs: live ? browser.overviewTabs : tabs, live: live, hiddenTab: hiddenTab,
                                        holdsPosition: holdsPosition, expandedFolder: $expandedFolder,
                                        folderJump: live ? folderJump : nil,
                                        folderMenu: folderMenu, tabMenu: tabMenu, space: zenSpace(of:),
                                        onCardFrame: onCardFrame, onOpen: onOpen)
                            } else if live {
                                // Not into the side safe areas on a wide page: their reach arrived a side at a
                                // time as a switch settled, and the centred cards jumped ~40 pt and back.
                                deck(keepsLeft: pinsColumn).ignoresSafeArea(.container, edges: wide ? [] : carouselEdges)
                            } else {
                                deckPreview(tabs, keepsLeft: pinsColumn)
                                    .ignoresSafeArea(.container, edges: wide ? [] : carouselEdges)
                            }
                        }
                    }
                    // Room for an open folder's name over its card's title.
                    .padding(.top, current == nil ? 0 : 24)
                }
            }
        }
    }

    /// On its side, sliding cards run to the screen's edges: cut at the safe area, they left a strip. The Duo's
    /// column has its own setting.
    private var carouselEdges: Edge.Set { railWidth == 0 ? .horizontal : [] }

    /// Close to the screen's own shape, like Yab, so a card reads as the page shrunk. On its side the deck
    /// is short, so cards take its height instead.
    private func cardSize(in size: CGSize) -> CGSize {
        let width = landscape ? min(size.width * 0.6, size.height * 0.84 * 1.6) : size.width * 0.72
        return CGSize(width: width, height: landscape ? size.height * 0.84 : min(width * 2.05, size.height * 0.84))
    }

    private func deckPreview(_ tabs: [BrowserTab], keepsLeft: Bool) -> some View {
        GeometryReader { geo in
            let card = cardSize(in: geo.size)
            let step = card.width * 0.92
            let tuck = tuckLimit(keepsLeft, deck: geo.size.width, card: card.width)
            // Centred where the live deck will be: on the selected tab if it's here, else the newest.
            let layout = DeckLayout(tabs, folder: browser.folder, expanded: nil)
            let focus = tabs.first { $0.id == browser.selectedID }.map { layout.slot[$0.id] ?? 0 } ?? layout.count - 1
            ZStack {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { _, tab in
                    let slot = layout.slot[tab.id] ?? 0
                    let depth = layout.depth[tab.id] ?? 0
                    let rel = CGFloat(slot - focus)
                    TabCard(tab: tab, width: card.width, height: card.height,
                            titleOpacity: depth > 0 ? 0 : max(0, 1 - Double(abs(rel)) * 2), imageHidden: false,
                            heading: layout.heading[tab.id] ?? .tab, onFrame: { _ in })
                        .equatable()
                        .modifier(StackDepth(depth: depth))
                        .scaleEffect(rel < 0 ? max(0.86, 1 + rel * 0.05) : 1)
                        .offset(x: rel < 0 ? max(rel * step * 0.25, tuck) : rel * step)
                        .zIndex(Double(slot) - Double(depth) * 0.01)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .allowsHitTesting(false)
    }

    /// How far left a tucked card may go. Beside the pins column they gather at the deck's edge: clipping
    /// the deck instead hid the folder headings' secondary-styled parts.
    private func tuckLimit(_ keepsLeft: Bool, deck width: CGFloat, card: CGFloat) -> CGFloat {
        keepsLeft ? -(width - card) / 2 : -.infinity
    }

    private func deck(keepsLeft: Bool) -> some View {
        GeometryReader { geo in
            let card = cardSize(in: geo.size)
            let cardWidth = card.width
            let cardHeight = card.height
            // Later cards slide in from the right over a mostly visible focused card, as in Yab.
            let step = cardWidth * 0.92
            let tuck = tuckLimit(keepsLeft, deck: geo.size.width, card: cardWidth)
            let layout = deckLayout
            let focused = focusedSlot
            let lifted = liftSlot ?? focused
            let position = pagePosition(in: layout) ?? scroll.progress

            ZStack {
                // Over (offset, tab) pairs: ForEach straight over the tabs left the deck frozen mid-swipe.
                ForEach(Array(browser.overviewTabs.enumerated()), id: \.element.id) { _, tab in
                    let slot = layout.slot[tab.id] ?? 0
                    let depth = layout.depth[tab.id] ?? 0
                    let stack = layout.stacks[slot]
                    let rel = CGFloat(slot) - position
                    // Swiping a card up to close: its title goes first so it never runs over the header,
                    // then the card shrinks a little and fades as it leaves. A folder's stack doesn't close.
                    let lift = slot == lifted && stack == nil ? min(scroll.lift, 0) : 0
                    // Pulled down it follows at a third of the finger and grows a touch, toward the page.
                    let pull = slot == lifted ? max(scroll.lift, 0) / 3 : 0
                    // Earlier tabs tuck in on the left. Layering follows deck order, like the app switcher:
                    // ordering by distance swapped the front card mid-scroll.
                    TabCard(tab: tab,
                            width: cardWidth, height: cardHeight,
                            titleOpacity: depth > 0 ? 0 : max(0, 1 - Double(abs(rel)) * 2) * max(0, 1 + Double(lift) / 40),
                            imageHidden: tab.id == hiddenTab || coveredTabs.contains(tab.id),
                            heading: layout.heading[tab.id] ?? .tab,
                            folderMenu: folderMenu,
                            tabMenu: slot == focused || voiceOver ? tabMenu : nil,
                            space: zenSpace(of: tab),
                            localFolders: tab.spaceID == nil ? browser.localFolders : nil,
                            onFrame: { onCardFrame(tab.id, $0) })
                        .equatable()
                        .modifier(StackDepth(depth: depth))
                        .scaleEffect((rel < 0 ? max(0.86, 1 + rel * 0.05) : 1) * (1 + lift / 1800) * (1 + pull / 600))
                        .offset(x: rel < 0 ? max(rel * step * 0.25, tuck) : rel * step, y: lift + pull)
                        .opacity(max(0, 1 + Double(lift) / 320))
                        .zIndex(Double(slot) - Double(depth) * 0.01)
                        .onTapGesture {
                            if let stack { expand(stack) } else { browser.select(tab); onOpen() }
                        }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(deckGesture(step: step, size: geo.size, card: cardWidth, tuck: tuck))
            .haptic(.impact(weight: .light), trigger: pullOpens)
            // Soft and faint, so the double pulse at the closing point stands out from them.
            .haptic(.impact(flexibility: .soft, intensity: 0.35), trigger: closeStep) { _, new in new > 0 && !closeArmed }
            .haptic(.success, trigger: closeArmed) { !$0 && $1 }
            // A new order keeps the selection, so nothing else brings its card back to the front.
            .onChange(of: tabOrder) { centerSelected(animated: false) }
        }
    }

    /// Opens a pinned site as a new tab of the shown workspace, growing it out of its fresh card.
    private func open(_ url: URL) {
        browser.open(url)
        onOpen()
    }

    /// Back to the tile's tab, growing out of its card; else a new tab growing out of the tile itself.
    private func openTile(_ id: String, _ url: URL, from tile: CGRect) {
        if browser.selectTile(id) { return onOpen() }
        browser.open(url)
        browser.tie(browser.selected, toTile: id)
        // Not yet measured, it would grow out of the screen's corner.
        if tile.isEmpty { onOpen() } else { onOpenFrom(tile) }
    }

    /// None under Reduce Motion: the deck's own moves across the screen, which it asks to drop. Drags still follow
    /// the finger, and cards still close up a gap.
    private func moving(_ animation: Animation) -> Animation? { reduceMotion ? nil : animation }

    /// Animated when the deck is on screen; instant under the page, which needs the final frame. The
    /// selected tab's folder lays out its cards, so the page has its own card to shrink onto.
    private func centerSelected(animated: Bool = true) {
        if let folder = browser.folder(of: browser.selected), browser.selected.spaceID == browser.space {
            expandedFolder = folder.id
        }
        let layout = deckLayout
        withAnimation(hiddenTab == nil && animated ? moving(.spring(response: 0.4, dampingFraction: 0.9)) : nil) {
            scroll.progress = CGFloat(browser.selectedID.flatMap { layout.slot[$0] } ?? max(0, layout.count - 1))
        }
    }

    private var deckLayout: DeckLayout {
        DeckLayout(browser.overviewTabs, folder: browser.folder, expanded: expandedFolder)
    }

    /// Under the page, the selected card's slot from the layout: the stored position lagged an update behind
    /// a sync, and the page shrank onto a stale card frame.
    private func pagePosition(in layout: DeckLayout) -> CGFloat? {
        guard hiddenTab != nil, !holdsPosition, let slot = browser.selectedID.flatMap({ layout.slot[$0] }) else { return nil }
        return CGFloat(slot)
    }

    /// Behind every page, so colours crossfade as pages slide: drawn on each page, a workspace's tint
    /// ended in a hard edge, and Private's dark scheme switched over at once when the slide settled.
    private var backdrop: some View {
        let items = switcherItems
        let position = scrub ?? CGFloat(items.firstIndex { $0.id == selectionID } ?? 1)
        let weight = { (i: Int) in Double(max(0, 1 - abs(position - CGFloat(i)))) }
        let spaces = account.zenWorkspaces?.spaces ?? []
        let privateIndex = items.firstIndex { $0.id == BrowserModel.privateSpace }
        return ZStack(alignment: .top) {
            // The system's scheme, not Private's dark one: Private darkens below in step with the slide.
            DeckBackdrop(tab: backdropTab).environment(\.colorScheme, colorScheme)
            if let privateIndex {
                Color(white: 0.07).opacity(0.9 * weight(privateIndex))
            }
            // A wash of each workspace's theme colour, like Zen's own sidebar.
            ForEach(items.indices.filter { weight($0) > 0 }, id: \.self) { i in
                if let color = spaces.first(where: { $0.id == items[i].id })?.color {
                    LinearGradient(colors: [color.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 320)
                        .opacity(weight(i))
                }
            }
        }
        .ignoresSafeArea()
    }

    /// The front card's tab for the backdrop: only on a live deck, never a locked Private one.
    private var backdropTab: BrowserTab? {
        guard tabLayout == .deck, device == nil,
              !(browser.space == BrowserModel.privateSpace && browser.privateLocked) else { return nil }
        let layout = deckLayout
        return layout.first.indices.contains(focusedSlot) ? layout.first[focusedSlot] : nil
    }

    private var focusedSlot: Int {
        min(max(scroll.nearest, 0), deckLayout.count - 1)
    }

    /// Fans a folder's stack out into its cards, starting where the stack stood.
    private func expand(_ folder: DeckFolder) {
        withAnimation(moving(.spring(response: 0.42, dampingFraction: 0.86))) { expandedFolder = folder.id }
    }

    /// The shown workspace's folders, in deck order, for the folders button.
    private var spaceFolders: [DeckFolder] {
        // Nothing from a locked Private space, not even folder names.
        guard let space = shownSpace, !(space == BrowserModel.privateSpace && browser.privateLocked) else { return [] }
        var seen = Set<String>()
        return browser.tabs(in: space).compactMap { browser.folder(of: $0) }
            .filter { seen.insert($0.id).inserted }
    }

    /// Opens a folder from the folders button and brings it into view: folders sit first, far from the selected tab.
    private func showFolderInShownSpace(_ id: String) {
        let before = browser.space
        commitShownSpace()
        if browser.space == before { showFolder(id) } else { pendingFolder = id }
    }

    private func showFolder(_ id: String) {
        guard let tab = browser.spaceTabs.first(where: { browser.folder(of: $0)?.id == id }) else { return }
        let before = deckLayout.slot
        withAnimation(moving(.spring(response: 0.42, dampingFraction: 0.86))) {
            expandedFolder = id
            scroll.progress = CGFloat(deckLayout.slot[tab.id] ?? 0)
        }
        jumpedFolder = before != deckLayout.slot
        folderJump = FolderJump(id: id)
    }

    private func collapse(_ folder: DeckFolder) {
        withAnimation(moving(.spring(response: 0.42, dampingFraction: 0.86))) {
            expandedFolder = nil
            let layout = deckLayout
            if let first = browser.spaceTabs.first(where: { browser.folder(of: $0)?.id == folder.id }) {
                scroll.progress = CGFloat(layout.slot[first.id] ?? 0)
            } else {
                scroll.progress = min(scroll.progress, CGFloat(layout.count - 1))
            }
        }
    }

    private func zenSpace(of tab: BrowserTab) -> ZenWorkspaces.Space? {
        guard !tab.isPrivate else { return nil }
        return account.zenWorkspaces?.spaces.first { $0.id == tab.spaceID }
    }

    /// Close All from the workspace title: the cards leave as a closed card does.
    private func clear(_ space: String?) {
        withAnimation(.smooth(duration: 0.35)) {
            browser.closeAll(in: space)
            scroll.progress = max(0, min(scroll.progress.rounded(), CGFloat(deckLayout.count - 1)))
        }
    }

    private var tabMenu: TabMenu {
        TabMenu(
            editor: ZenFolderEditor(account: account, browser: browser),
            newFolder: { tab in
                folderName = ""
                folderFor = tab
            },
            close: { tab in
                let inFront = deckLayout.slot[tab.id] == focusedSlot
                withAnimation(.smooth(duration: 0.35)) {
                    browser.close(tab, inPlace: true)
                    settleAfterClosing(inFront: inFront)
                }
            }
        )
    }

    private var folderMenu: FolderMenu {
        FolderMenu(
            isExpanded: { $0.id == expandedFolder },
            expand: expand,
            collapse: collapse,
            openedTabs: { folder in browser.spaceTabs.filter { browser.folder(of: $0)?.id == folder.id && $0.wasOpened } },
            closeOpened: { folder in
                withAnimation(.smooth(duration: 0.35)) {
                    for tab in browser.spaceTabs where browser.folder(of: tab)?.id == folder.id && tab.wasOpened {
                        browser.close(tab, inPlace: true)
                    }
                }
            },
            workspaces: { account.zenWorkspaces?.spaces ?? [] },
            move: { folder, space in
                guard let local = folder.local else { return }
                ZenFolderEditor(account: account, browser: browser).moveLocalFolder(local, to: space)
            },
            ungroup: { folder in
                guard let local = folder.local else { return }
                withAnimation(.snappy) { browser.ungroup(local) }
            },
            delete: { deletingFolder = $0 }
        )
    }

    private func deckGesture(step: CGFloat, size: CGSize, card: CGFloat, tuck: CGFloat) -> some Gesture {
        let height = size.height
        return DragGesture(minimumDistance: 8)
            .updating($deckTouched) { _, touched, _ in touched = true }
            .onChanged { value in
                // Its travel while the last card still flies off is not the next card's: taken whole, that one jumped.
                if closingCard { return dragSkipped = value.translation }
                let travel = CGSize(width: value.translation.width - dragSkipped.width,
                                    height: value.translation.height - dragSkipped.height)
                if dragAxis == nil {
                    CardMenuHost.finishLanding()
                    dragAxis = abs(value.translation.width) > abs(value.translation.height) ? .horizontal : .vertical
                    dragOrigin = scroll.progress
                    if dragAxis == .vertical {
                        liftSlot = slot(at: value.startLocation.x, deck: size.width, card: card, step: step, tuck: tuck)
                    }
                }
                if dragAxis == .horizontal, let origin = dragOrigin {
                    scroll.progress = rubberBand(origin - travel.width / step)
                } else {
                    scroll.lift = travel.height
                    let past = scroll.lift < -Self.closeDistance
                    let step = past ? closeStep : max(0, Int(-scroll.lift / Self.tickSpacing))
                    if past != closeArmed || step != closeStep, deckLayout.stacks[liftSlot ?? focusedSlot] == nil {
                        closeStep = step
                        closeArmed = past
                    }
                }
            }
            .onEnded { value in
                let skipped = dragSkipped
                dragSkipped = .zero
                // Over before the last card had gone: it never took hold of a card.
                if closingCard || dragAxis == nil { return }
                defer { dragAxis = nil; dragOrigin = nil; closeStep = 0; closeArmed = false }
                if dragAxis == .horizontal, let origin = dragOrigin {
                    let predicted = origin - (value.predictedEndTranslation.width - skipped.width) / step
                    let target = min(max(predicted.rounded(), 0), CGFloat(deckLayout.count - 1))
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { scroll.progress = target }
                    return
                }
                let dy = value.translation.height - skipped.height
                let predicted = value.predictedEndTranslation.height - skipped.height
                // A long drag flicked back the other way is called off; a jitter before a flick isn't.
                let up = dy < -Self.closeDistance, down = dy > 90
                let slot = liftSlot ?? focusedSlot
                if deckLayout.stacks[slot] == nil, (up && predicted < 0) || (!down && predicted < -400) {
                    close(slot, height: height, velocity: value.velocity.height)
                } else if (down && predicted > 0) || (!up && predicted > 360) {
                    open(slot)
                } else {
                    withAnimation(.snappy) { scroll.lift = 0 }
                }
            }
    }

    /// The system took the touch, for its home swipe or a call: that never reaches onEnded, and the card hung half
    /// lifted while the next drag still held it.
    private func cancelDeckDrag() {
        dragSkipped = .zero
        guard dragAxis != nil else { return }
        dragAxis = nil
        dragOrigin = nil
        closeStep = 0
        closeArmed = false
        withAnimation(.snappy) {
            scroll.lift = 0
            scroll.progress = CGFloat(max(0, focusedSlot))
        }
    }

    /// The topmost card under `x`, placed as the deck draws it; the front one if none is.
    private func slot(at x: CGFloat, deck width: CGFloat, card: CGFloat, step: CGFloat, tuck: CGFloat) -> Int {
        for slot in stride(from: deckLayout.count - 1, through: 0, by: -1) {
            let rel = CGFloat(slot) - scroll.progress
            let scale = rel < 0 ? max(0.86, 1 + rel * 0.05) : 1
            let center = width / 2 + (rel < 0 ? max(rel * step * 0.25, tuck) : rel * step)
            if abs(x - center) <= card * scale / 2 { return slot }
        }
        return focusedSlot
    }

    /// Resists dragging past the first and last card.
    private func rubberBand(_ value: CGFloat) -> CGFloat {
        let last = CGFloat(deckLayout.count - 1)
        if value < 0 { return value / 3 }
        if value > last { return last + (value - last) / 3 }
        return value
    }

    /// Pulling a card down opens it, as swiping one up closes it; it grows from where the pull left it.
    private func open(_ slot: Int) {
        let layout = deckLayout
        guard layout.first.indices.contains(slot) else { return }
        pullOpens += 1
        if let stack = layout.stacks[slot] {
            expand(stack)
            withAnimation(.snappy) { scroll.lift = 0 }
            return
        }
        browser.select(layout.first[slot])
        onOpen()
    }

    /// The front card's neighbour takes its place. Behind it the slot onChange keeps the front card in front: clamped
    /// here first, the last one lost its place to the card before it.
    private func settleAfterClosing(inFront: Bool) {
        guard inFront else { return }
        scroll.progress = max(0, min(scroll.progress.rounded(), CGFloat(deckLayout.count - 1)))
    }

    private func close(_ slot: Int, height: CGFloat, velocity: CGFloat) {
        let layout = deckLayout
        guard layout.first.indices.contains(slot) else { return }
        let tab = layout.first[slot]
        let inFront = slot == focusedSlot
        closingCard = true
        // On at the flick's speed: an ease-in from rest stopped the card where the finger let go.
        let distance = -height - scroll.lift
        withAnimation(moving(.interpolatingSpring(duration: 0.25, bounce: 0, initialVelocity: distance < 0 ? max(0, velocity / distance) : 0))) {
            scroll.lift = -height
        } completion: {
            // One animated update: the card leaves while still off screen (resetting its lift first
            // made it pop back), and every later card slides into the gap.
            withAnimation(.smooth(duration: 0.35)) {
                browser.close(tab, inPlace: true)
                scroll.lift = 0
                settleAfterClosing(inFront: inFront)
            }
            closingCard = false
        }
    }

    private var switcherItems: [SpaceSwitcher.Item] {
        let incognito = SpaceSwitcher.Item(id: BrowserModel.privateSpace, title: String(localized: "Private"))
        let local = SpaceSwitcher.Item(id: Self.localSpace, title: String(localized: "\(browser.tabs(in: nil).count) Tabs"))
        var zen = (account.zenWorkspaces?.spaces ?? []).map {
            SpaceSwitcher.Item(id: $0.id, title: [$0.icon, $0.name].compactMap { $0 }.joined(separator: " "))
        }
        // The default workspace stands first and takes the place of this iPhone's own tabs.
        let home = browser.defaultSpace
        if let index = zen.firstIndex(where: { $0.id == home }) { zen.insert(zen.remove(at: index), at: 0) }
        // Zen's ordinary tabs sync per device with no workspace, so each device gets its own entry.
        let devices = account.recentClients.map {
            SpaceSwitcher.Item(id: Self.devicePrefix + $0.clientId, title: ($0.deviceType == .mobile ? "📱 " : "💻 ") + NewTabView.shortName($0.clientName))
        }
        var items = [incognito] + (home == nil ? [local] : []) + zen + devices
        // A workspace Zen no longer lists (sync off, signed out, deleted there) keeps its tabs reachable.
        let orphans = Set(browser.tabs.compactMap(\.spaceID)).subtracting(items.map(\.id)).sorted()
        items += orphans.map { SpaceSwitcher.Item(id: $0, title: String(localized: "Other Tabs")) }
        return items
    }

    private static let devicePrefix = "device:"

    static let barGap: CGFloat = 8

    /// Follows the menu's contents through withAnimation, so the button doesn't pop: the switcher picks
    /// a workspace with animations disabled, which silenced an animation modifier.
    @State private var showsMoreButton = false

    /// Empty: the buttons share the bottom bar, and the workspace's name is on the pill. Still a
    /// bar, so grid cells fade under the status bar.
    private var topBar: some View {
        Color.clear
        .frame(height: 8)
        .padding(.horizontal, 20)
        // Here, not on the body: the top bar is always on screen, and the body's chain was too long to type-check.
        .onAppear { showsMoreButton = hasMoreMenu }
        .onChange(of: deckTouched) { if !deckTouched { cancelDeckDrag() } }
        .onChange(of: returns) { scroll.lift = 0 }
        .onChange(of: scrub == nil) { _, still in if !still { CardMenuHost.finishLanding() } }
        .onChange(of: hasMoreMenu) { _, has in
            // Under a page the menu just closed is that page's, and its button stays.
            if !has, hiddenTab == nil { LeavingMenu.hide() }
            withAnimation(.spring(duration: 0.3)) { showsMoreButton = has }
        }
    }

    private var settingsButton: some View {
        Button("Settings", systemImage: "gear", action: onSettings)
            .labelStyle(.iconOnly)
            .frame(width: 48, height: 48)
            .glassEffect(.regular.interactive(), in: .circle)
            .contextMenu {
                if account.zenWorkspaces != nil {
                    Button("Edit Workspaces…", systemImage: "square.grid.2x2", action: onEditWorkspaces)
                }
            }
            .font(.title3)
            .foregroundStyle(.primary)
            .modifier(SheetSource(id: "settings", namespace: sheetSource))
    }

    private var canUnloadOthers: Bool {
        guard let space = shownSpace, space != BrowserModel.privateSpace else { return false }
        return !browser.unloadable(in: space).isEmpty
    }

    private var closeAllCount: Int {
        guard let space = shownSpace, !(space == BrowserModel.privateSpace && browser.privateLocked) else { return 0 }
        return browser.closable(in: space).count
    }

    private var hasMoreMenu: Bool { canUnloadOthers || closeAllCount > 0 || !spaceFolders.isEmpty }

    /// Always in sight, unlike the long-press menus nobody guessed. Folders last, nearest the finger.
    @ViewBuilder private var moreButton: some View {
        if showsMoreButton {
            EquatableView(content: OverviewMoreMenu(
                canUnload: canUnloadOthers, closeCount: closeAllCount, folders: spaceFolders,
                unload: { commitShownSpace(); browser.unloadOthers(in: browser.space) },
                closeAll: { commitShownSpace(); clear(browser.space) },
                showFolder: showFolderInShownSpace))
            .transition(.scale(scale: 0.5).combined(with: .opacity))
        }
    }

    private var newTabButton: some View {
        Button("New Tab", systemImage: "plus") {
            // A tab opened before the switcher committed went to the workspace being left.
            commitShownSpace()
            onNewTab()
        }
            .labelStyle(.iconOnly)
            .font(.title3)
            .frame(width: 48, height: 48)
            .glassEffect(.regular.interactive(), in: .circle)
            .foregroundStyle(.primary)
            // Was the workspace title's menu; the title is gone, the name being on the pill.
            .contextMenu {
                let count = closeAllCount
                if count > 0 {
                    Button("Close All \(count) Tabs", systemImage: "xmark.square", role: .destructive) {
                        commitShownSpace()
                        clear(browser.space)
                    }
                }
            }
            .accessibilityIdentifier("overviewNewTab")
    }

    private var underPageBar: Bool { hiddenTab != nil && railWidth == 0 && !barOnTop }

    private var bottomBar: some View {
        // No GlassEffectContainer: inside one the switcher's drawn pill rendered under the glass, frosted.
        HStack(spacing: 10) {
                // All the buttons share the bottom bar; the Duo's stand in its camera column.
                if railWidth == 0 {
                    settingsButton
                    moreButton
                }
                // With only this iPhone's tabs there is nothing to switch between.
                if switcherItems.count > 1 {
                    SpaceSwitcher(items: switcherItems,
                                  selection: Binding(get: { selectionID }, set: select), scrub: $scrub)
                } else {
                    Spacer()
                }
                if railWidth == 0 { newTabButton }
        }
        // Same size and place as the page's bar, so going to the deck reads as one bar changing.
        .padding(.horizontal, 16)
        .padding(.trailing, underColumn ? railWidth : 0)
        // Under a page, that page's bar turns into this one: seen through its glass, this one doubled every button.
        // Not zero: it takes the taps while a page lands.
        .opacity(underPageBar ? 0.002 : 1)
        .accessibilityHidden(underPageBar)
        .onChange(of: OverviewBar(labels: switcherItems.map(\.title),
                                  selected: switcherItems.firstIndex { $0.id == selectionID } ?? 1,
                                  hasMore: showsMoreButton), initial: true) { onBar($1) }
    }
}

/// Its own equatable view: the overview redraws every second or so, and the menu needn't rebuild with it.
private struct OverviewMoreMenu: View, Equatable {
    let canUnload: Bool
    let closeCount: Int
    let folders: [DeckFolder]
    let unload: () -> Void
    let closeAll: () -> Void
    let showFolder: (String) -> Void

    static func == (a: Self, b: Self) -> Bool {
        a.canUnload == b.canUnload && a.closeCount == b.closeCount && a.folders == b.folders
    }

    var body: some View {
        Menu {
            if canUnload {
                Button("Unload Other Tabs", systemImage: "moon.zzz", action: unload)
            }
            if closeCount > 0 {
                Button("Close All \(closeCount) Tabs", systemImage: "xmark.square", role: .destructive, action: closeAll)
            }
            if !folders.isEmpty {
                Divider()
                ForEach(folders, id: \.id) { folder in
                    Button(folder.name) { showFolder(folder.id) }
                }
            }
        } label: {
            Label("More", systemImage: "ellipsis").labelStyle(.iconOnly).font(.title3).frame(width: 35, height: 35)
        }
        // Fixed: by default the menu put its last item at the top, away from the button.
        .menuOrder(.fixed)
        // Glass button style, not glassEffect(.interactive()): the interactive glass took every other tap from the menu.
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .foregroundStyle(.primary)
        .accessibilityIdentifier("overviewMore")
    }
}

private struct TabCard: View {
    let tab: BrowserTab
    let width: CGFloat
    let height: CGFloat
    /// Only the focused card shows its title; neighbours' labels would run under it.
    let titleOpacity: Double
    /// Under the page only the image hides: the title stays, so the shrinking page uncovers it
    /// gradually instead of it popping in once the page has landed.
    let imageHidden: Bool
    var heading: CardHeading = .tab
    var folderMenu: FolderMenu?
    /// The long-press menu of the front card: a tucked card jumped over its neighbours as the system lifted it.
    var tabMenu: TabMenu?
    /// The Zen workspace the tab is in, for its folders; nil for this iPhone's tabs and private ones.
    var space: ZenWorkspaces.Space?
    /// This iPhone's folders, for one of its own tabs; nil for a workspace's or a private tab.
    var localFolders: [LocalFolder]?
    let onFrame: (CGRect) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if case .stack(let folder, let count) = heading {
                    FolderLabel(folder: folder, detail: "\(count)", font: .headline, folderMenu: folderMenu)
                } else {
                    HStack(spacing: 8) {
                        SiteIcon(host: tab.url?.host(), size: 26, fetch: !tab.isPrivate)
                        Text(tab.title).font(.headline).lineLimit(1)
                        if tab.isPinned, !tab.fromZenFolder {
                            Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary)
                        }
                        if tab.reloadsWhenOpened {
                            Image(systemName: "moon.zzz").font(.caption).foregroundStyle(.secondary)
                                .accessibilityLabel("Not Loaded")
                        }
                    }
                    // A folder's card names its folder above the title, without moving the card.
                    .overlay(alignment: .topLeading) {
                        if case .member(let folder) = heading {
                            FolderLabel(folder: folder, detail: nil, font: .footnote, folderMenu: folderMenu).offset(y: -24)
                        }
                    }
                }
            }
            .padding(.leading, 6)
            .opacity(titleOpacity)
            TabCardPicture(tab: tab, width: width, height: height, hidden: imageHidden,
                           tabMenu: heading.isTab ? tabMenu : nil, space: space, localFolders: localFolders, onFrame: onFrame)
                .equatable()
        }
        .frame(width: width)
    }
}

/// A deck card's picture with its menu, apart from the title: that fades on every frame of a drag, and the menu was
/// built again each time.
private struct TabCardPicture: View {
    let tab: BrowserTab
    let width: CGFloat
    let height: CGFloat
    let hidden: Bool
    let tabMenu: TabMenu?
    let space: ZenWorkspaces.Space?
    let localFolders: [LocalFolder]?
    let onFrame: (CGRect) -> Void

    var body: some View {
        CardImage(tab: tab, width: width, height: height)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onFrame($0) }
            // On the picture alone, in its shape, as in the grid: a long press lifts the card, not its title.
            .accessibilityElement()
            .accessibilityLabel(tab.title)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("deckCard")
            // After the element is made, so VoiceOver offers the menu on the card.
            .modifier(CardContextMenu(card: CardImage(tab: tab, width: width, height: height, shadow: false),
                                      menu: tabMenu, space: space, local: localFolders != nil))
            .opacity(hidden ? 0 : 1)
    }
}

/// The folder's name with a chevron that opens what can be done with it.
struct FolderLabel: View {
    let folder: DeckFolder
    let detail: String?
    let font: Font
    let folderMenu: FolderMenu?

    var body: some View {
        Menu {
            if let folderMenu {
                if folderMenu.isExpanded(folder) {
                    Button("Collapse", systemImage: "rectangle.compress.vertical") { folderMenu.collapse(folder) }
                } else {
                    Button("Expand", systemImage: "rectangle.expand.vertical") { folderMenu.expand(folder) }
                }
                if folder.local != nil {
                    let spaces = folderMenu.workspaces()
                    if !spaces.isEmpty {
                        Menu("Move to Workspace", systemImage: "arrow.up.forward.square") {
                            ForEach(spaces) { space in
                                Button([space.icon, space.name].compactMap { $0 }.joined(separator: " ")) {
                                    folderMenu.move(folder, space)
                                }
                            }
                        }
                    }
                    Button("Ungroup", systemImage: "folder.badge.minus") { folderMenu.ungroup(folder) }
                }
                if !folderMenu.openedTabs(folder).isEmpty {
                    // A Zen folder's tabs only unload; this iPhone's close for good.
                    Button(folder.local == nil ? "Unload Opened Tabs" : "Close Tabs", systemImage: "xmark") {
                        folderMenu.closeOpened(folder)
                    }
                }
                Button("Delete Folder…", systemImage: "trash", role: .destructive) { folderMenu.delete(folder) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "folder.fill").foregroundStyle(.secondary)
                Text(folder.name).lineLimit(1)
                if let detail { Text(detail).foregroundStyle(.secondary) }
                Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .font(font)
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .disabled(folderMenu == nil)
    }
}

/// What a card's title row shows: its page, a folder's whole stack, or a page that belongs to a folder.
enum CardHeading: Equatable {
    case tab
    case stack(DeckFolder, count: Int)
    case member(DeckFolder)

    /// A stack stands for its folder, whose menu is on its name.
    var isTab: Bool { if case .stack = self { false } else { true } }
}

/// What a card's title menu can do: folders, and closing.
@MainActor
struct TabMenu {
    let editor: ZenFolderEditor
    let newFolder: (BrowserTab) -> Void
    let close: (BrowserTab) -> Void
}

/// What the chevron by a folder's name can do; the deck owns the state these touch.
struct FolderMenu {
    let isExpanded: (DeckFolder) -> Bool
    let expand: (DeckFolder) -> Void
    let collapse: (DeckFolder) -> Void
    let openedTabs: (DeckFolder) -> [BrowserTab]
    let closeOpened: (DeckFolder) -> Void
    /// Where a folder of this iPhone's tabs can move to.
    let workspaces: () -> [ZenWorkspaces.Space]
    let move: (DeckFolder, ZenWorkspaces.Space) -> Void
    let ungroup: (DeckFolder) -> Void
    /// Asks first; the deck shows the confirmation.
    let delete: (DeckFolder) -> Void
}

/// Where each card sits: a slot along the deck, shared by a collapsed folder's cards, which stack under
/// its first one at increasing depth.
struct DeckLayout {
    private(set) var slot: [BrowserTab.ID: Int] = [:]
    private(set) var depth: [BrowserTab.ID: Int] = [:]
    private(set) var heading: [BrowserTab.ID: CardHeading] = [:]
    /// The folder whose stack fills a slot.
    private(set) var stacks: [Int: DeckFolder] = [:]
    /// Each slot's front card.
    private(set) var first: [BrowserTab] = []
    var count: Int { first.count }

    init(_ tabs: [BrowserTab], folder: (BrowserTab) -> DeckFolder?, expanded: String?) {
        var stackSlot: [String: Int] = [:]
        let sizes = Dictionary(tabs.compactMap { folder($0)?.id }.map { ($0, 1) }, uniquingKeysWith: +)
        for tab in tabs {
            guard let owner = folder(tab) else {
                slot[tab.id] = first.count
                first.append(tab)
                continue
            }
            if owner.id == expanded {
                slot[tab.id] = first.count
                heading[tab.id] = .member(owner)
                first.append(tab)
            } else if let shared = stackSlot[owner.id] {
                slot[tab.id] = shared
                depth[tab.id] = tabs.filter { slot[$0.id] == shared }.count - 1
            } else {
                stackSlot[owner.id] = first.count
                slot[tab.id] = first.count
                stacks[first.count] = owner
                heading[tab.id] = .stack(owner, count: sizes[owner.id] ?? 1)
                first.append(tab)
            }
        }
    }
}

/// A card deeper in a folder's stack: nudged left and down a size, so the edges show like a fanned pile.
private struct StackDepth: ViewModifier {
    let depth: Int

    func body(content: Content) -> some View {
        let shown = CGFloat(min(depth, 3))
        content
            .scaleEffect(1 - shown * 0.04)
            .offset(x: -shown * 20)
            .brightness(-shown * 0.04)
            .opacity(depth > 3 ? 0 : 1)
    }
}

/// The site's favicon, or a letter badge until (or unless) one loads.
struct SiteIcon: View {
    let host: String?
    let size: CGFloat
    /// Off for private tabs: fetching would write the site's icon to disk.
    var fetch = true
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let host, let image = Favicons.shared.icon(host).image {
                let plate = colorScheme == .dark && Favicons.shared.icon(host).needsPlate
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(plate ? size * 0.12 : 0)
                    .background(plate ? Color.white.opacity(0.9) : .clear)
                    .clipShape(.rect(cornerRadius: size * 0.22, style: .continuous))
            } else {
                let letter = host?.replacingOccurrences(of: "www.", with: "").first.map { String($0).uppercased() } ?? "•"
                Text(letter)
                    .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Color.secondary.opacity(0.6), in: .rect(cornerRadius: size * 0.28, style: .continuous))
            }
        }
        .frame(width: size, height: size)
        .task(id: host) {
            if let host, fetch { await Favicons.shared.load(host) }
        }
    }
}

/// A pinned site as Zen draws its essentials: a soft rounded tile with the icon in the middle.
struct PinTile: View {
    let url: URL?
    /// Pale while no tab of it is open, as Zen's unloaded essentials are.
    var dimmed = false
    /// With the tile's frame on screen, for a page to grow out of it.
    let onOpen: (URL, CGRect) -> Void
    @State private var frame = CGRect.zero

    var body: some View {
        Button { url.map { onOpen($0, frame) } } label: {
            SiteIcon(host: url?.host(), size: 26)
                .opacity(dimmed ? 0.4 : 1)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(.primary.opacity(dimmed ? 0.04 : 0.08), in: .rect(cornerRadius: 16, style: .continuous))
                .contentShape(.rect(cornerRadius: 16))
                .animation(.default, value: dimmed)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }
}

/// Pins laid out like Zen's essentials grid: up to five per row, filling the width.
struct PinGrid: View {
    static let columnWidth: CGFloat = 52
    let urls: [(id: String, url: URL?)]
    /// For Zen's pins and essentials: the long-press title that removes the one with this record id.
    var removeTitle: ((String) -> String?)? = nil
    /// Set for other lists, such as bookmarks: the remove item calls this instead of editing Zen.
    var removeSymbol: String? = nil
    var onRemove: ((String) -> Void)? = nil
    /// Pinned tabs, whose menu says Unpin; no badge, the essentials/pinned switch already tells them apart.
    var pinnedIDs: Set<String> = []
    /// One row that scrolls sideways once there are more than four, for tight places like the deck.
    var singleRow = false
    /// Stands first and scrolls away with the tiles, such as the essentials/pinned switch.
    var leading: AnyView? = nil
    /// One column that scrolls, beside the deck on a wide screen, as Zen keeps pins in its sidebar.
    var column = false
    /// For essentials and pinned tabs: the tile goes back to its own tab, and is pale while none is open.
    var onOpenTile: ((String, URL, CGRect) -> Void)? = nil
    let onOpen: (URL) -> Void
    @Environment(AccountService.self) private var account
    @Environment(BrowserModel.self) private var browser
    @State private var leadingWidth: CGFloat = 0

    var body: some View {
        if column {
            ScrollView {
                VStack(spacing: 8) {
                    leading
                    ForEach(urls, id: \.id) { tile($0) }
                }
            }
            .scrollIndicators(.hidden)
            .frame(width: Self.columnWidth)
        } else if singleRow, urls.count > 4 || leading != nil {
            // With a leading view, always this branch: switching between a long and a short list kept the
            // view, so a switch there could animate instead of being built anew.
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    if let leading {
                        leading.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { leadingWidth = $0 }
                    }
                    ForEach(urls, id: \.id) { tile($0).containerRelativeFrame(.horizontal) { length, _ in rowTileWidth(length) } }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollDisabled(urls.count <= 4)
            // The header's padding stays the resting inset, but tiles scroll out to the screen's edges.
            .scrollClipDisabled()
        } else {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: max(1, min(urls.count, singleRow ? 4 : 5)))
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(urls, id: \.id) { tile($0) }
            }
        }
    }

    /// Four and a half once they scroll, so the cut-off tile shows there's more; up to four share what's left.
    private func rowTileWidth(_ length: CGFloat) -> CGFloat {
        if urls.count > 4 { return (length - 8 * 8) / 9 * 2 + 8 }
        let count = CGFloat(urls.count)
        return max(0, (length - leadingWidth - 8 * count) / count)
    }

    private func tile(_ item: (id: String, url: URL?)) -> some View {
                PinTile(url: item.url, dimmed: onOpenTile != nil && browser.tab(forTile: item.id) == nil) { url, frame in
                    if let onOpenTile { onOpenTile(item.id, url, frame) } else { onOpen(url) }
                }
                    .contextMenu {
                        if let url = item.url {
                            Button("Copy Link", systemImage: "link") { ActionFeedback.copy(url) }
                        }
                        if let title = removeTitle?(item.id) {
                            Button(title, systemImage: removeSymbol ?? (pinnedIDs.contains(item.id) ? "pin.slash" : "star.slash"),
                                   role: .destructive) {
                                if let onRemove { onRemove(item.id) } else { Task { if !(await account.removeFromZen(item.id)) { ActionFeedback.failed() } } }
                            }
                        }
                    }
    }
}

/// Workspace pages side by side at a fractional `index`; only the one or two in view are built. Animatable,
/// so a settling switch passes through every page in between rather than fading to the last.
private struct SpacePager<Page: View>: View, Animatable {
    var index: CGFloat
    let ids: [String]
    let width: CGFloat
    /// How far a page's cards may run past its sides, into the side safe areas.
    var bleed: CGFloat = 0
    @ViewBuilder let page: (String) -> Page

    var animatableData: CGFloat {
        get { index }
        set { index = newValue }
    }

    var body: some View {
        let low = min(max(Int(index.rounded(.down)), 0), ids.count - 1)
        let high = min(max(Int(index.rounded(.up)), 0), ids.count - 1)
        ZStack {
            ForEach(Array(Set([low, high])).sorted(), id: \.self) { i in
                // Clipped at its own sides: a deck's tucked cards run past the screen's left edge and
                // covered the neighbour sliding in there. Not top and bottom, where the space's tint
                // runs on under the bars.
                page(ids[i])
                    .mask { Rectangle().padding(.vertical, -2000).padding(.horizontal, -bleed) }
                    .id(ids[i])
                    .offset(x: (CGFloat(i) - index) * (width + 24 + 2 * bleed))
            }
        }
    }
}

/// Equal when its inputs are: the closures only touch their owner's state, so a kept copy acts the same.
/// Spares the hidden deck a re-render on every touch of a bar lift or tab swipe.
extension TabSwitcherView: Equatable {
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.hiddenTab == b.hiddenTab && a.coveredTabs == b.coveredTabs && a.holdsPosition == b.holdsPosition && a.returns == b.returns
            && a.railWidth == b.railWidth && a.underColumn == b.underColumn
    }
}

/// Equal when its inputs are; `onFrame` only forwards to the deck's owner, so a kept copy acts the same.
/// Spares every card a re-render on each frame of a workspace slide.
extension TabCard: Equatable {
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.tab === b.tab && a.width == b.width && a.height == b.height
            && a.titleOpacity == b.titleOpacity && a.imageHidden == b.imageHidden && a.heading == b.heading
            && (a.folderMenu == nil) == (b.folderMenu == nil) && (a.tabMenu == nil) == (b.tabMenu == nil)
            && a.space?.id == b.space?.id && a.space?.folders == b.space?.folders && a.localFolders == b.localFolders
    }
}

/// Equal when its inputs are, as the card itself.
extension TabCardPicture: Equatable {
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.tab === b.tab && a.width == b.width && a.height == b.height && a.hidden == b.hidden
            && (a.tabMenu == nil) == (b.tabMenu == nil)
            && a.space?.id == b.space?.id && a.space?.folders == b.space?.folders && a.localFolders == b.localFolders
    }
}

/// A card's picture of its page, with its corners and shadow; also drawn over a shrinking page.
struct CardImage: View {
    let tab: BrowserTab
    let width: CGFloat
    let height: CGFloat
    static let deckRadius: CGFloat = 34
    var radius = deckRadius
    var shadow = true

    var body: some View {
        Group {
            if let image = tab.snapshot {
                // Cropped from the top left, as the page reads: centred, a wide page lost its left edge.
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: width, height: height, alignment: .topLeading)
            } else if tab.url == nil {
                BlankTab(spaceID: tab.spaceID, offset: tab.startPageOffset)
                    // A new offset alone didn't redraw the card's copy.
                    .id(tab.startPageOffset)
            } else {
                Color(.secondarySystemBackground)
                    .overlay(SiteIcon(host: tab.url?.host(), size: 56, fetch: !tab.isPrivate))
            }
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        // Shadow of a plain shape behind the card: on the clipped snapshot it was redrawn every frame.
        .background {
            if shadow {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.black)
                    .shadow(color: .black.opacity(0.25), radius: 18, x: -6, y: 8)
            }
        }
    }
}

/// Behind the deck, the front card's page blurred and dimmed, so the deck takes on the site's
/// colours. Blurred once into a tiny image: a live blur over the whole screen ran on every deck frame.
private struct DeckBackdrop: View {
    let tab: BrowserTab?
    @Environment(\.colorScheme) private var colorScheme
    /// The last picture, held under the next one as it fades in: two half-faded pictures let the material flash through.
    @State private var under: UIImage?
    @State private var shown: (tab: BrowserTab.ID, image: UIImage)?

    /// The picture to blur: another tab's, or the same tab's newer one.
    private struct Source: Equatable {
        let tab: BrowserTab.ID?
        let image: UIImage?
    }

    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial)
            // In at once: fading in as well, it let the material flash through.
            if let under { picture(under).transition(.asymmetric(insertion: .identity, removal: .opacity)).zIndex(1) }
            if let shown {
                picture(shown.image)
                    .id(shown.tab)
                    .transition(.opacity)
                    // Kept as it leaves: without one it fell behind the material, a grey jump in one frame.
                    .zIndex(2)
            }
        }
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.4), value: shown?.tab)
        .task(id: Source(tab: tab?.id, image: tab?.snapshot)) {
            // Off the main thread: a page's fresh picture comes as it shrinks to its card, and blurring it there dropped frames.
            var next: (tab: BrowserTab.ID, image: UIImage)?
            if let tab, let image = tab.snapshot, let blurred = await Self.blurred(image) { next = (tab.id, blurred) }
            guard !Task.isCancelled else { return }
            if next == nil {
                under = nil
            } else if next?.tab != shown?.tab, under == nil {
                // Not in mid-fade: the picture on its way in would stand full at once.
                under = shown?.image
            }
            shown = next
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { under = nil }
        }
    }

    private func picture(_ image: UIImage) -> some View {
        Image(uiImage: image).resizable().interpolation(.medium).scaledToFill()
            // Darker in dark mode: at half, a white page left the deck a flat grey.
            .overlay(Color(.systemBackground).opacity(colorScheme == .dark ? 0.72 : 0.5))
            // One layer as it fades: faded apart, the picture showed before its dimming did, a flash.
            .compositingGroup()
    }

    /// A few: a full-size picture stays alive as the key, and each visit to a page makes a new one.
    nonisolated(unsafe) private static let cache = {
        let cache = NSCache<UIImage, UIImage>()
        cache.countLimit = 4
        return cache
    }()
    nonisolated private static let context = CIContext()

    @concurrent nonisolated private static func blurred(_ image: UIImage) async -> UIImage? {
        if let hit = cache.object(forKey: image) { return hit }
        let size = CGSize(width: 48, height: 48 * image.size.height / max(image.size.width, 1))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let input = CIImage(image: small) else { return nil }
        let blur = input.clampedToExtent().applyingGaussianBlur(sigma: 4).cropped(to: input.extent)
        guard let cg = context.createCGImage(blur, from: input.extent) else { return nil }
        let result = UIImage(cgImage: cg)
        cache.setObject(result, forKey: image)
        return result
    }
}
