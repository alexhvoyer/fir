import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// The tab overview as a grid, as in Safari: a workspace's tabs side by side. A closed folder is one
/// cell; an open one gets its own row under its name.
struct TabGrid: View {
    @Environment(BrowserModel.self) private var browser
    @Environment(\.isLandscape) private var landscape
    @Environment(\.isWideScreen) private var wide
    let tabs: [BrowserTab]
    /// Off for a workspace sliding in beside the shown one: drawn, never touched or measured.
    let live: Bool
    /// The tab whose page is on top; its picture stays hidden so it isn't drawn twice.
    let hiddenTab: BrowserTab.ID?
    /// A page is growing out of its cell: the grid doesn't scroll under it.
    let holdsPosition: Bool
    @Binding var expandedFolder: String?
    /// A folder picked from the folders button: scrolled to its name.
    let folderJump: FolderJump?
    let folderMenu: FolderMenu?
    let tabMenu: TabMenu?
    let space: (BrowserTab) -> ZenWorkspaces.Space?
    let onCardFrame: (BrowserTab.ID, CGRect) -> Void
    let onOpen: () -> Void

    /// Tabs whose cells are flying off to the left; each closes once its cell is off screen.
    @State private var closing: Set<BrowserTab.ID> = []
    /// A cell keeps its identity across sections, so a folder opening fans its cards out of the pile
    /// and moves its neighbours, instead of the rows crossfading.
    @Namespace private var cells

    /// Smaller than the deck's: a cell is under half the screen wide. The page's mask lands on it.
    static let radius: CGFloat = 22
    private static let spacing: CGFloat = 14
    private static let margin: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            // Wide but not on its side: the Duo's open screen, where Safari shows three page-shaped cells.
            // Screen shape, not grid area: bars made a near-square grid read wide.
            let minWidth: CGFloat = wide && !landscape ? 260 : 160
            let columns = max(2, Int((geo.size.width - 2 * Self.margin + Self.spacing) / (minWidth + Self.spacing)))
            let width = (geo.size.width - 2 * Self.margin - CGFloat(columns - 1) * Self.spacing) / CGFloat(columns)
            // Upright, a cell keeps the top of the page; on a wide screen the cell is wide too.
            let height = width * (wide ? 0.7 : 1.38)
            ScrollViewReader { proxy in
                ScrollView {
                    // Not LazyVGrid: its cells kept a page's picture hidden after the page closed, though the
                    // grid itself had updated. The deck draws every card too.
                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(sections) { section in
                            if let folder = section.folder {
                                FolderLabel(folder: folder, detail: nil, font: .headline, folderMenu: live ? folderMenu : nil)
                                    .padding(.top, 8)
                                    .id(FolderJump.anchor(folder.id))
                                    // A folder that opens with the pick gets its name only now; the yield may come first.
                                    .onAppear {
                                        guard live, folderJump?.id == folder.id else { return }
                                        withAnimation(.smooth) { proxy.scrollTo(FolderJump.anchor(folder.id), anchor: .top) }
                                    }
                            }
                            // One layout per section, not a stack per row: a cell moving up a row stays the
                            // same view, so it slides there instead of popping in.
                            GridRows(columns: columns, spacing: Self.spacing, rowSpacing: 22) {
                                ForEach(section.cells) {
                                    cell($0, width: width, height: height, screen: geo.size.width)
                                        .matchedGeometryEffect(id: $0.id, in: cells)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Self.margin)
                    // Room above for a closed folder's pile.
                    .padding(.vertical, 20)
                }
                .scrollDisabled(!live)
                .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
                // A card still landing from its menu would hang over the cells moving away.
                .onScrollPhaseChange { _, phase in if phase == .interacting { CardMenuHost.finishLanding() } }
                .onAppear {
                    centreNeighbour(in: proxy)
                    reveal(in: proxy)
                }
                // Under the page the grid keeps the selected cell in view, so the page has a cell to land on.
                // Not in view: closing the selected tab jumped the grid to centre the next one.
                .onChange(of: browser.selectedID) { if hiddenTab != nil, !holdsPosition { reveal(in: proxy) } }
                // A workspace switched to in the overview opens on its selected cell.
                .onChange(of: live) { if live { reveal(in: proxy) } }
                .onChange(of: holdsPosition) { if !holdsPosition { reveal(in: proxy) } }
                // Not while a page grows out of its cell: the grid jumped under it. It centres once the page covers it.
                .onChange(of: hiddenTab) { if hiddenTab != nil, !holdsPosition { reveal(in: proxy) } }
                .onChange(of: expandedFolder) { if hiddenTab != nil { reveal(in: proxy) } }
                .onChange(of: folderJump) {
                    guard let folderJump else { return }
                    // On the next update: the folder's own section only appears once it opens.
                    Task {
                        await Task.yield()
                        withAnimation(.smooth) { proxy.scrollTo(FolderJump.anchor(folderJump.id), anchor: .top) }
                    }
                }
            }
        }
        .allowsHitTesting(live)
    }

    /// Centres the selected tab's cell. On the next update: its folder may only now be opening.
    private func reveal(in proxy: ScrollViewProxy) {
        guard live, let id = browser.selectedID, tabs.contains(where: { $0.id == id }) else { return }
        Task {
            await Task.yield()
            proxy.scrollTo(id, anchor: .center)
        }
    }

    /// A neighbour sliding in, at once: it arrives on the cell the live grid will centre, so the switch ends without a jump.
    private func centreNeighbour(in proxy: ScrollViewProxy) {
        guard !live, let id = browser.selectedID, tabs.contains(where: { $0.id == id }) else { return }
        proxy.scrollTo(id, anchor: .center)
    }

    private struct GridSection: Identifiable {
        let id: String
        /// Named only for an open folder; the other sections are plain runs of cells.
        let folder: DeckFolder?
        var cells: [Cell]
    }

    private enum Cell: Identifiable {
        case tab(BrowserTab)
        /// A closed folder: its first tab's picture with the rest piled behind.
        case stack(DeckFolder, front: BrowserTab, count: Int, others: [BrowserTab.ID])

        var id: BrowserTab.ID {
            switch self {
            case .tab(let tab), .stack(_, let tab, _, _): tab.id
            }
        }
    }

    private var sections: [GridSection] {
        let layout = DeckLayout(tabs, folder: browser.folder, expanded: expandedFolder)
        let byFolder = Dictionary(grouping: tabs) { browser.folder(of: $0)?.id }
        var sections: [GridSection] = []
        for (slot, front) in layout.first.enumerated() {
            let cell: Cell
            var folder: DeckFolder?
            if let stack = layout.stacks[slot], case .stack(_, let count) = layout.heading[front.id] {
                cell = .stack(stack, front: front, count: count,
                              others: (byFolder[stack.id] ?? []).map(\.id).filter { $0 != front.id })
            } else {
                cell = .tab(front)
                if case .member(let owner) = layout.heading[front.id] { folder = owner }
            }
            if let last = sections.last, last.folder?.id == folder?.id {
                sections[sections.count - 1].cells.append(cell)
            } else {
                sections.append(GridSection(id: folder?.id ?? "run-\(front.id)", folder: folder, cells: [cell]))
            }
        }
        return sections
    }

    @ViewBuilder private func cell(_ cell: Cell, width: CGFloat, height: CGFloat, screen: CGFloat) -> some View {
        switch cell {
        case .tab(let tab):
            tabCell(tab, width: width, height: height, screen: screen)
        case .stack(let folder, let front, let count, let others):
            VStack(spacing: 8) {
                picture(front, width: width, height: height)
                    .background {
                        // The pile behind: two edges peeking out above, as the deck fans its stacks.
                        ForEach(1..<min(count, 3), id: \.self) { depth in
                            RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                                .fill(Color(.systemGray3).opacity(1 - Double(depth) * 0.35))
                                .scaleEffect(x: 1 - CGFloat(depth) * 0.08, y: 1)
                                .offset(y: -CGFloat(depth) * 8)
                        }
                    }
                FolderLabel(folder: folder, detail: "\(count)", font: .footnote, folderMenu: live ? folderMenu : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: width)
            // Where the folder's other cards come from as it opens, and go back to as it closes.
            .background {
                ForEach(others, id: \.self) { Color.clear.matchedGeometryEffect(id: $0, in: cells) }
            }
            .contentShape(.rect)
            .onTapGesture { withAnimation(.snappy) { expandedFolder = folder.id } }
            .id(front.id)
        }
    }

    private func tabCell(_ tab: BrowserTab, width: CGFloat, height: CGFloat, screen: CGFloat) -> some View {
        GridCell(tab: tab, width: width, height: height, hidden: tab.id == hiddenTab,
                 live: live, tabMenu: tabMenu, space: space(tab),
                 leaving: closing.contains(tab.id), flight: screen,
                 onFrame: { onCardFrame(tab.id, $0) }, onClose: { close(tab) }) {
            browser.select(tab)
            onOpen()
        }
        .equatable()
        .id(tab.id)
    }

    /// The cell flies off, then the tab closes on a timer: the animation's completion didn't always come.
    /// Unmarked, a cell still here (Undo, a Zen unload) slides back.
    private func close(_ tab: BrowserTab) {
        guard let tabMenu, !closing.contains(tab.id) else { return }
        // Read live: a kept cell's closure still holds the environment it was made with.
        guard !UIAccessibility.isReduceMotionEnabled else { return tabMenu.close(tab) }
        closing.insert(tab.id)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(GridCell.flightTime))
            // The tab as it is now: a sync or an unload may have replaced it under this id, or removed it.
            if let current = browser.tabs.first(where: { $0.id == tab.id }) { tabMenu.close(current) }
            // Not before the removal has played out: a view still leaving watches the mark and would turn back.
            try? await Task.sleep(for: .seconds(0.5))
            closing.remove(tab.id)
        }
    }

    private func picture(_ tab: BrowserTab, width: CGFloat, height: CGFloat) -> some View {
        GridPicture(tab: tab, width: width, height: height, hidden: tab.id == hiddenTab, live: live) {
            onCardFrame(tab.id, $0)
        }
    }
}

/// A tab's picture in the grid, measured so the page can grow out of it.
private struct GridPicture: View {
    let tab: BrowserTab
    let width: CGFloat
    let height: CGFloat
    /// Under its own page: not drawn twice.
    let hidden: Bool
    let live: Bool
    let onFrame: (CGRect) -> Void

    var body: some View {
        ZStack {
            if !hidden { CardImage(tab: tab, width: width, height: height, radius: TabGrid.radius) }
        }
        .frame(width: width, height: height)
        // With `live`: a grid sliding in goes live only once it stands still, and the page grew out of its old place.
        .onGeometryChange(for: CGRect?.self) { live ? $0.frame(in: .global) : nil } action: { frame in
            if let frame { onFrame(frame) }
        }
    }
}

/// One tab in the grid: its picture with a close button, and its title under it. Swiped left, as in
/// Safari, it follows the finger and closes past a third of its width.
private struct GridCell: View {
    let tab: BrowserTab
    let width: CGFloat
    let height: CGFloat
    let hidden: Bool
    let live: Bool
    let tabMenu: TabMenu?
    let space: ZenWorkspaces.Space?
    /// Its tab is closing: the cell flies this far left, and slides back if it is still here after.
    let leaving: Bool
    let flight: CGFloat
    let onFrame: (CGRect) -> Void
    let onClose: () -> Void
    let onSelect: () -> Void
    @State private var dragX: CGFloat = 0
    /// A fling's speed, so the cell flies on at it rather than stopping and starting again.
    @State private var flingVelocity: CGFloat = 0
    /// Over its neighbours from the first move until it has slid back, not only while the finger is down.
    @State private var lifted = false

    static let flightTime = 0.3

    /// A Zen folder's tab only unloads, so one never opened has nothing to swipe away.
    private var swipes: Bool { tabMenu != nil && !hidden && !leaving && (!tab.fromZenFolder || tab.wasOpened) }

    var body: some View {
        VStack(spacing: 8) {
            // No selected outline, as in the deck (owner's choice).
            GridPicture(tab: tab, width: width, height: height, hidden: hidden, live: live, onFrame: onFrame)
                // On the picture alone: around the title too, the lift took the card's shadow in and cut it square.
                .modifier(CardContextMenu(card: CardImage(tab: tab, width: width, height: height, radius: TabGrid.radius, shadow: false),
                                          menu: hidden ? nil : tabMenu, space: space, local: tab.spaceID == nil))
                .overlay(alignment: .topTrailing) {
                    // A Zen folder's tab only unloads here, as its swipe does in the deck; closing is in the menu.
                    if tabMenu != nil, !hidden, !tab.fromZenFolder || tab.wasOpened {
                        Button(tab.fromZenFolder ? "Unload Tab" : "Close Tab",
                               systemImage: tab.fromZenFolder ? "moon.zzz" : "xmark", action: onClose)
                            .labelStyle(.iconOnly)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .frame(width: 28, height: 28)
                            .background(.regularMaterial, in: .circle)
                            .padding(8)
                    }
                }
            HStack(spacing: 6) {
                SiteIcon(host: tab.url?.host(), size: 16, fetch: !tab.isPrivate)
                Text(tab.title.isEmpty ? tab.url?.host() ?? String(localized: "New Tab") : tab.title)
                    .font(.footnote)
                    .lineLimit(1)
                if tab.isPinned, !tab.fromZenFolder {
                    Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary)
                }
                if tab.reloadsWhenOpened {
                    Image(systemName: "moon.zzz").font(.caption2).foregroundStyle(.secondary)
                        .accessibilityLabel("Not Loaded")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The title goes first: sliding over the next cell, the two titles ran into each other.
            .opacity(max(0, 1 - abs(dragX) / 30))
        }
        .frame(width: width)
        .offset(x: dragX)
        .zIndex(lifted ? 1 : 0)
        .contentShape(.rect)
        // On its way out it opens nothing: the tab is about to close.
        .allowsHitTesting(!leaving)
        .onTapGesture(perform: onSelect)
        // No press effect of its own: a grown cell overflowed the snapshot the menu lifts, which cut it.
        .gesture(SidewaysPan(enabled: swipes, changed: { lifted = true; dragX = Self.follow($0) }, ended: endSwipe))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gridCell")
        .onChange(of: leaving) { fly() }
    }

    /// Off to the left from wherever it is, and home once unmarked: a view SwiftUI revives for an Undo
    /// mid-removal still holds the old offset.
    private func fly() {
        lifted = true
        if leaving {
            // Flung, it keeps the finger's speed; closed by its button, it starts from rest.
            let distance = -flight - dragX
            withAnimation(flingVelocity < 0 && distance < 0
                          ? .interpolatingSpring(duration: Self.flightTime, bounce: 0, initialVelocity: flingVelocity / distance)
                          : .easeIn(duration: Self.flightTime)) { dragX = -flight }
            flingVelocity = 0
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { dragX = 0 } completion: {
                if !leaving { lifted = false }
            }
        }
    }

    /// Left with the finger; right only with growing resistance, as in Safari, since that way doesn't close.
    private static func follow(_ translation: CGFloat) -> CGFloat {
        translation < 0 ? translation : translation * 90 / (translation + 90)
    }

    private func endSwipe(translation: CGFloat, velocity: CGFloat) {
        // Flung back to the right, it stays, however far it got.
        guard (translation < -width / 3 && velocity < 300) || velocity < -800 else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { dragX = 0 } completion: { lifted = false }
            return
        }
        // It flies on from where the finger let it go.
        flingVelocity = velocity
        onClose()
    }
}

/// Equal when its inputs are: the closures only act on the tab, so a kept copy acts the same. A page opening or
/// closing rebuilt every cell and its menu, not only its own.
extension GridCell: Equatable {
    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.tab === b.tab && a.width == b.width && a.height == b.height && a.hidden == b.hidden && a.live == b.live
            && (a.tabMenu == nil) == (b.tabMenu == nil)
            && a.space?.id == b.space?.id && a.space?.folders == b.space?.folders
            && a.leaving == b.leaving && a.flight == b.flight
    }
}

/// Starts only on a sideways move, either way, so the grid still scrolls.
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let changed: (CGFloat) -> Void
    let ended: (_ translation: CGFloat, _ velocity: CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> TouchDownPan {
        let pan = TouchDownPan()
        pan.delegate = context.coordinator
        pan.swipes = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: TouchDownPan, context: Context) {
        pan.swipes = enabled
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func handleUIGestureRecognizerAction(_ pan: TouchDownPan, context: Context) {
        let translation = pan.travel
        switch pan.state {
        case .changed: changed(translation)
        case .ended: ended(translation, pan.velocity(in: pan.view).x)
        case .cancelled, .failed: ended(0, 0)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? TouchDownPan, pan.swipes else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}

/// A pan that measures from where the finger came down.
private final class TouchDownPan: UIPanGestureRecognizer {
    var swipes = true
    private var start: CGPoint?

    /// From where the finger came down, not translation: a pan recognized late, after a busy main
    /// thread, counts only the moves after it, and a whole flick read as zero.
    var travel: CGFloat {
        guard let start else { return 0 }
        return location(in: view).x - start.x
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        if start == nil { start = touches.first?.location(in: view) }
    }

    override func reset() {
        super.reset()
        start = nil
    }
}

/// Rows of fixed-width cells, each row as tall as its tallest cell.
private struct GridRows: Layout {
    let columns: Int
    let spacing: CGFloat
    let rowSpacing: CGFloat

    /// Each cell measured once per change, not again for every proposal and for placing.
    struct Cache {
        var sizes: [CGSize]
        var rows: [CGFloat]
    }

    func makeCache(subviews: Subviews) -> Cache {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return Cache(sizes: sizes, rows: rowHeights(sizes))
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = makeCache(subviews: subviews)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let sizes = cache.sizes
        let width = sizes.prefix(columns).reduce(0) { $0 + $1.width } + CGFloat(max(0, min(columns, sizes.count) - 1)) * spacing
        return CGSize(width: proposal.width ?? width,
                      height: cache.rows.reduce(0, +) + CGFloat(max(0, cache.rows.count - 1)) * rowSpacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        var y = bounds.minY
        for (row, height) in cache.rows.enumerated() {
            var x = bounds.minX
            for index in row * columns..<min((row + 1) * columns, subviews.count) {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(cache.sizes[index]))
                x += cache.sizes[index].width + spacing
            }
            y += height + rowSpacing
        }
    }

    private func rowHeights(_ sizes: [CGSize]) -> [CGFloat] {
        stride(from: 0, to: sizes.count, by: columns).map { start in
            sizes[start..<min(start + columns, sizes.count)].map(\.height).max() ?? 0
        }
    }
}

/// A folder picked from the folders button. Each pick is new, so picking the same folder again still scrolls.
struct FolderJump: Equatable {
    let id: String
    let token = UUID()

    static func anchor(_ id: String) -> String { "folder-" + id }
}
