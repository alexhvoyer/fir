import SwiftUI
import MozillaAppServices

/// Safari-style group switcher: one glass capsule whose labels slide under the finger. The selection is a
/// tinted glass pill at the centre; while dragging it turns to clear glass that magnifies the labels
/// passing under it, as Safari's does. Letting go settles on the nearest label and selects it.
struct SpaceSwitcher: View {
    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
    }

    let items: [Item]
    @Binding var selection: String
    /// The fractional item index under the capsule while switching, for the pages to follow; nil at rest.
    @Binding var scrub: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Each label's width, measured.
    @State private var widths: [String: CGFloat] = [:]
    @State private var stripWidth: CGFloat = 0
    /// The strip position under the capsule's centre while dragging; nil when resting on `selection`.
    @State private var position: CGFloat?
    /// 1 while a finger holds the lens up, 0 at rest; animates both ways, so letting go eases it down.
    @State private var lift: CGFloat = 0
    @State private var dragStart: CGFloat?
    /// Where the current drag began; a different one means a new drag, whatever became of the last.
    @State private var dragOrigin: CGPoint?
    /// Down while a finger is on the strip; a drag the system cancels never reaches onEnded.
    @GestureState private var touching = false
    /// Counts settles, so only the latest one's completion makes its target the selection.
    @State private var settles = 0

    var body: some View {
        GeometryReader { geo in
            let current = position.map(nearest) ?? selection
            strip(width: geo.size.width, current: current)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                // Under the lens only its bent copy shows; the plain labels would double it.
                .mask {
                    Rectangle().overlay {
                        if position != nil {
                            Capsule().frame(width: pillWidth * (1 + 0.08 * lift), height: 40 * (1 + 0.08 * lift)).blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
                }
                .haptic(.selection, trigger: current)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { stripWidth = $0 }
        }
        .mask { Self.edgeFade }
        .contentShape(.capsule)
        .gesture(drag)
        // Cancelled mid-drag: settle on whatever is under the lens rather than staying half-way.
        .onChange(of: touching) {
            guard !touching, dragStart != nil, let position else { return }
            dragStart = nil
            dragOrigin = nil
            settle(on: nearest(position), from: scrub)
        }
        .frame(height: 48)
        .glassEffect(.regular, in: .capsule)
        .overlay { lens }
    }

    /// The labels in a row, slid so `position` (or the selection) sits at the centre.
    /// `solid` draws plain colours: the lens shader can't capture the vibrant ones glass text uses.
    private func strip(width: CGFloat, current: String, solid: Bool = false) -> some View {
            HStack(spacing: Self.spacing) {
                ForEach(items) { item in
                    label(item, selected: item.id == current, solid: solid, cap: width)
                        // At rest the pill draws the selected title itself, crisp on its tint.
                        .opacity(position == nil && item.id == selection ? 0 : 1)
                        // A size ignores offsets and effects; the lens copy's equal labels don't write.
                        // Rounded up: a pill a fraction too narrow cut its title short.
                        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.up) } action: { w in
                            guard !solid, widths[item.id] != w else { return }
                            widths[item.id] = w
                        }
                }
            }
            .padding(.vertical, 4)
            .fixedSize()
            .offset(x: width / 2 - (position ?? centers[selection] ?? width / 2))
    }

    /// The selection pill, as wide as the label under it: a light pill with the title at rest; while
    /// dragging a lens over a copy of the labels, bent at its rim by a shader. Glass can't refract the labels
    /// itself: they are the bar's glass content, which other glass doesn't see on a device.
    private var lens: some View {
        LensBody(lift: lift, size: CGSize(width: pillWidth, height: 40),
                 title: items.first { $0.id == selection }?.title ?? "", showsCopy: position != nil) {
            strip(width: stripWidth, current: position.map(nearest) ?? selection, solid: true)
                .frame(width: stripWidth, height: 48, alignment: .leading)
        }
        .allowsHitTesting(false)
    }

    private var pillWidth: CGFloat {
        guard let position else { return widths[selection] ?? 100 }
        let f = fraction(position)
        let low = items[min(max(Int(f.rounded(.down)), 0), items.count - 1)].id
        let high = items[min(max(Int(f.rounded(.up)), 0), items.count - 1)].id
        let a = widths[low] ?? 100, b = widths[high] ?? 100
        return a + (b - a) * (f - f.rounded(.down))
    }

    fileprivate static let spacing: CGFloat = 4

    fileprivate static var edgeFade: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                               .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                       startPoint: .leading, endPoint: .trailing)
    }

    /// Each label's centre along the strip, from the widths. Centres measured in the strip's coordinate
    /// space moved with the drag, and with two writers (strip and lens copy) layout could loop forever.
    private var centers: [String: CGFloat] {
        var x: CGFloat = 0
        var result: [String: CGFloat] = [:]
        for item in items {
            guard let width = widths[item.id] else { break }
            result[item.id] = x + width / 2
            x += width + Self.spacing
        }
        return result
    }

    /// A label is at most this share of the switcher: a long name's pill ran over the capsule's own rim.
    fileprivate static let maxShare: CGFloat = 0.72

    private func label(_ item: Item, selected: Bool, solid: Bool, cap width: CGFloat) -> some View {
        Text(item.title)
            .font(.headline)
            .lineLimit(1)
            .frame(maxWidth: width > 0 ? width * Self.maxShare - 36 : nil)
            .padding(.horizontal, 18)
            .frame(height: 40)
            .foregroundStyle(solid ? Color(selected ? .label : .secondaryLabel) : selected ? .primary : .secondary)
            .contentShape(.capsule)
            .onTapGesture { settle(on: item.id, from: index(of: selection)) }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                // A new drag starts from where the strip is now, even mid-settle.
                if dragOrigin != value.startLocation {
                    dragOrigin = value.startLocation
                    dragStart = position ?? centers[selection] ?? 0
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { lift = 1 }
                }
                let start = dragStart ?? centers[selection] ?? 0
                position = clamped(start - value.translation.width)
                scrub = position.map(fraction)
            }
            .onEnded { value in
                let target = nearest(clamped((dragStart ?? 0) - value.predictedEndTranslation.width))
                dragStart = nil
                dragOrigin = nil
                settle(on: target, from: scrub)
            }
    }

    /// Slides labels and pages to `target` together, then makes it the selection in one still update.
    private func settle(on target: String, from start: CGFloat?) {
        if scrub == nil { scrub = start }
        settles += 1
        let settle = settles
        // Finished once the spring stops: at logical completion the pages were still ~36 pt short, and the
        // still update jumped them, leaving one screen edge unfilled.
        // Under Reduce Motion the workspaces swap in place rather than slide by.
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9), completionCriteria: .removed) {
            lift = 0
            position = centers[target]
            scrub = index(of: target)
        } completion: {
            // A drag or settle that began meanwhile owns the strip now and finishes the job itself.
            guard settle == settles, dragOrigin == nil else { return }
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                selection = target
                position = nil
                scrub = nil
            }
        }
    }

    private func index(of id: String) -> CGFloat {
        CGFloat(items.firstIndex { $0.id == id } ?? 0)
    }

    /// Where `x` falls between the labels' centres, as a fractional item index.
    private func fraction(_ x: CGFloat) -> CGFloat {
        let points = items.compactMap { centers[$0.id] }
        guard points.count == items.count, let first = points.first else { return index(of: selection) }
        if x <= first { return 0 }
        for i in 1..<points.count where x <= points[i] {
            return CGFloat(i - 1) + (x - points[i - 1]) / max(points[i] - points[i - 1], 1)
        }
        return CGFloat(points.count - 1)
    }

    private func clamped(_ x: CGFloat) -> CGFloat {
        let all = items.compactMap { centers[$0.id] }
        guard let low = all.min(), let high = all.max() else { return x }
        return min(max(x, low), high)
    }

    private func nearest(_ x: CGFloat) -> String {
        items.min { abs((centers[$0.id] ?? .infinity) - x) < abs((centers[$1.id] ?? .infinity) - x) }?.id ?? selection
    }
}

/// The switcher at rest, for the page's bar to turn into. The selected label is centred by the layout, not by measured
/// widths, which come a frame late.
struct SpaceSwitcherStill {
    let bar: OverviewBar
    let width: CGFloat

    private var title: String { bar.labels.indices.contains(bar.selected) ? bar.labels[bar.selected] : "" }

    private func label(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .lineLimit(1)
            .frame(maxWidth: max(0, width * SpaceSwitcher.maxShare - 36))
            .fixedSize()
            // Never animated: growing from nothing as a page came in, the text kept its animation running for good.
            .transaction(value: width) { $0.animation = nil }
            .padding(.horizontal, 18)
            .frame(height: 40)
    }

    /// The other labels, drawn in the bar's glass.
    var labels: some View {
        label(title).hidden()
            .overlay(alignment: .leading) {
                HStack(spacing: SpaceSwitcher.spacing) { ForEach(bar.labels.prefix(bar.selected).indices, id: \.self) { label(bar.labels[$0]) } }
                    .fixedSize()
                    .alignmentGuide(.leading) { $0[.trailing] + SpaceSwitcher.spacing }
            }
            .overlay(alignment: .trailing) {
                HStack(spacing: SpaceSwitcher.spacing) { ForEach(bar.labels.indices.dropFirst(bar.selected + 1), id: \.self) { label(bar.labels[$0]) } }
                    .fixedSize()
                    .alignmentGuide(.trailing) { $0[.leading] - SpaceSwitcher.spacing }
            }
            .foregroundStyle(.secondary)
            .frame(width: width, height: 48)
            .mask { SpaceSwitcher.edgeFade }
    }

    /// The selected workspace's pill, drawn over the glass.
    var pill: some View {
        label(title)
            .foregroundStyle(Color(.label))
            .background { Capsule().fill(Color(.label).opacity(0.14)) }
            .frame(width: width, height: 48)
    }
}

/// The switcher's pill, raised into a lens by `lift`. Animatable, so the shader's magnify and bend ease
/// with the scale; at 0 the copy matches the plain title, and swapping them shows no jump.
private struct LensBody<Copy: View>: View, Animatable {
    var lift: CGFloat
    let size: CGSize
    let title: String
    let showsCopy: Bool
    @ViewBuilder let copy: Copy

    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        ZStack {
            if showsCopy {
                copy
                    // A margin around the capsule, so the bent rim has labels beyond it to draw from.
                    .frame(width: size.width + 32, height: 48)
                    .clipped()
                    .layerEffect(ShaderLibrary.glassLens(.float2(16, 4), .float2(size), .float(1 + 0.08 * lift),
                                                         .float(0.6 * lift)),
                                 maxSampleOffset: CGSize(width: 16, height: 16))
                    .frame(width: size.width, height: size.height)
                    .clipShape(.capsule)
                    .transition(.identity)
            } else {
                // No crossfade with the lens: both copies at once read as doubled text.
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(Color(.label))
                    // As the label's: a capped pill ends the name in an ellipsis.
                    .padding(.horizontal, 18)
                    .transition(.identity)
            }
        }
        .frame(width: size.width, height: size.height)
        // Drawn, not glass: glass over the bar's glass rendered with soft dark ends on the device, unlike
        // the simulator. A flat light fill and a lit rim match Safari's pill and lens.
        .background { Capsule().fill(Color(.label).opacity(0.14 - 0.09 * lift)) }
        .overlay {
            Capsule().strokeBorder(
                LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.12), .white.opacity(0.35)],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 1)
            .opacity(lift)
        }
        .scaleEffect(1 + 0.08 * lift)
    }
}

/// One Zen workspace: title, essentials, then its pinned tabs and folders.
struct ZenSpacePage: View {
    let space: ZenWorkspaces.Space
    let essentials: [ZenWorkspaces.Tab]
    let onOpen: (URL) -> Void
    let onOpenTile: (String, URL, CGRect) -> Void

    var body: some View {
        // Never on its side: a wide screen puts the pins in a column beside the lists instead.
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !essentials.isEmpty {
                    PinGrid(urls: essentials.map { ($0.id, $0.url) },
                            removeTitle: { _ in String(localized: "Remove from Essentials") }, onOpenTile: onOpenTile,
                            onOpen: onOpen)
                }
                ZenSpaceSections(space: space, onOpen: onOpen)
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }
}

/// A workspace's pinned tabs and folders as lists, for its page without tabs.
struct ZenSpaceSections: View {
    let space: ZenWorkspaces.Space
    let onOpen: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !space.tabs.isEmpty { section(title: nil, tabs: space.tabs) }
            ForEach(space.folders) { section(title: $0.name, tabs: $0.tabs) }
            if space.tabs.isEmpty && space.folders.allSatisfy(\.tabs.isEmpty) {
                Text("No pinned tabs or folders in this space. Tabs you open here stay in it, on this iPhone only.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func section(title: String?, tabs: [ZenWorkspaces.Tab]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Label(title, systemImage: "folder").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }
            VStack(spacing: 0) {
                ForEach(tabs) { tab in
                    Button { tab.url.map(onOpen) } label: {
                        HStack(spacing: 12) {
                            SiteIcon(host: tab.url?.host(), size: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tab.title.isEmpty ? String(localized: "Untitled") : tab.title).lineLimit(1)
                                if let host = tab.url?.host() {
                                    Text(host).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(.rect)
                    }
                    .foregroundStyle(.primary)
                }
            }
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
        }
    }
}

/// Another device's open tabs, most recently used first; a tap opens one here as a new tab.
struct RemoteTabsPage: View {
    let client: ClientRemoteTabs
    let onOpen: (URL) -> Void

    var body: some View {
        // Pinned tabs are Zen's workspace pins, already shown with their workspaces.
        let tabs = client.remoteTabs.filter { !$0.pinned }.sorted { $0.lastUsed > $1.lastUsed }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label(NewTabView.shortName(client.clientName),
                      systemImage: client.deviceType == .mobile ? "smartphone" : "laptopcomputer")
                    .font(.brandHeading(.title2))
                    .lineLimit(1)
                if tabs.isEmpty {
                    Text("No open tabs on this device.").font(.footnote).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(tabs.enumerated()), id: \.offset) { _, tab in
                            let url = tab.urlHistory.first.flatMap(URL.init(string:))
                            Button { url.map(onOpen) } label: {
                                HStack(spacing: 12) {
                                    SiteIcon(host: url?.host(), size: 32)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tab.title.isEmpty ? String(localized: "Untitled") : tab.title).lineLimit(1)
                                        if let host = url?.host() {
                                            Text(host).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(.rect)
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }
}

/// Above a workspace's tab deck: every pinned site as one row of icons. No title: the name is on the pill.
struct ZenSpaceHeader: View {
    let space: ZenWorkspaces.Space
    let essentials: [ZenWorkspaces.Tab]
    let onOpen: (URL) -> Void
    let onOpenTile: (String, URL, CGRect) -> Void
    /// Off where the pins stand in a column beside the deck instead.
    var pinsInRow = true

    var body: some View {
        VStack(alignment: .leading) {
            // On a wide screen the pins stand in a column beside the deck instead.
            if pinsInRow {
                ZenSpacePins(space: space, essentials: essentials, onOpen: onOpen, onOpenTile: onOpenTile)
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A workspace's essentials or its pinned tabs: a row above the deck, or a column beside it on a wide screen.
struct ZenSpacePins: View {
    let space: ZenWorkspaces.Space
    let essentials: [ZenWorkspaces.Tab]
    let onOpen: (URL) -> Void
    let onOpenTile: (String, URL, CGRect) -> Void
    var column = false
    /// Workspaces showing their pinned tabs instead of essentials, comma-separated.
    @AppStorage("pinsShownSpaces") private var pinsShownSpaces = ""

    var body: some View {
        // A folder's tabs are cards in the deck. One kind at a time: after many essentials, pins sat off-screen.
        let both = !essentials.isEmpty && !space.tabs.isEmpty
        let showsPins = essentials.isEmpty || both && pinsShownSpaces.split(separator: ",").contains { $0 == space.id }
        let pins = showsPins ? space.tabs : essentials
        if !pins.isEmpty {
            // First in the row, so it scrolls away with the tiles: once scrolling, which kind is plain.
            let kindSwitch = both ? AnyView(PinsKindSwitch(showsPins: Binding(get: { showsPins }, set: { pins in
                var ids = pinsShownSpaces.split(separator: ",").map(String.init).filter { $0 != space.id }
                if pins { ids.append(space.id) }
                pinsShownSpaces = ids.joined(separator: ",")
            }), vertical: column)) : nil
            PinGrid(urls: pins.map { ($0.id, $0.url) }, removeTitle: { _ in
                showsPins ? String(localized: "Unpin") : String(localized: "Remove from Essentials")
            }, pinnedIDs: showsPins ? Set(pins.map(\.id)) : [], singleRow: !column, leading: kindSwitch,
                    column: column, onOpenTile: onOpenTile, onOpen: onOpen)
        }
    }
}

/// Essentials or pinned tabs, as tall as a pin tile. Not a segmented Picker: it can't be that tall, and on
/// launch it wrote its first segment back, forgetting the choice.
private struct PinsKindSwitch: View {
    @Binding var showsPins: Bool
    /// Stacked in the wide screen's column, side by side in the row.
    let vertical: Bool
    private static let half: CGFloat = 44

    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        let shift = showsPins ? Self.half : 0
        layout {
            half(pins: false, "Essentials", systemImage: "star")
            // Tilted like the pin on a pinned tile.
            half(pins: true, "Pinned", systemImage: "pin", tilt: 45)
        }
        // One thumb that slides: a matched pair swapped places without moving once the switch became glass.
        .background(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(0.14))
                .frame(width: Self.half, height: Self.half)
                .offset(x: vertical ? 0 : shift, y: vertical ? shift : 0)
                .animation(.snappy, value: showsPins)
        }
        .padding(4)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16, style: .continuous))
    }

    private func half(pins: Bool, _ title: LocalizedStringKey, systemImage: String, tilt: Double = 0) -> some View {
        let on = showsPins == pins
        return Button {
            showsPins = pins
        } label: {
            Label { Text(title) } icon: { Image(systemName: systemImage).rotationEffect(.degrees(tilt)) }
                .labelStyle(.iconOnly)
                .symbolVariant(on ? .fill : .none)
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(on ? .primary : .secondary)
                .frame(width: Self.half, height: Self.half)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The private deck before any private tab is open.
struct PrivateEmptyPage: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").font(.largeTitle)
            Text("Private Browsing").font(.brandHeading(.title2))
            Text("Pages you open here aren't saved, and their cookies and site data are gone when you close the last private tab.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Stands in for private tabs while they're locked: in the deck, and over a private page.
struct PrivateLockedPage: View {
    @Environment(BrowserModel.self) private var browser
    @Environment(\.scenePhase) private var scenePhase
    /// Over a page there's no tab switcher to leave by; it gets its own way out.
    var offersLeave = false
    /// Off while it only slides past in the switcher, so Face ID doesn't come up uninvited.
    var asks = true

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill").font(.largeTitle)
            Text("Private Tabs Are Locked").font(.brandHeading(.title3))
            Button("Unlock") { Task { await browser.unlockPrivate() } }
                .buttonStyle(.glassProminent)
                .modifier(ProminentLabel())
            if offersLeave {
                Button("Go to Tabs") { browser.leavePrivate() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Asks at once when shown, and again on coming back to Fir.
        .task(id: scenePhase) {
            if asks, scenePhase == .active { await browser.unlockPrivate() }
        }
    }
}

/// Puts pages in Zen folders and takes them out, in Zen too; shared by the page's menu and the deck's cards.
@MainActor
struct ZenFolderEditor {
    let account: AccountService
    let browser: BrowserModel

    /// Adds a pin or an essential under an id the tab already has. Undone here before it landed, it goes from Zen
    /// too, after the upload, which would otherwise bring it back.
    /// `putBack`: Zen kept it after all, so its mark returns.
    private func upload(_ url: URL, of tab: BrowserTab, id: String, in space: ZenWorkspaces.Space?, essential: Bool,
                        kept: @escaping () -> Bool, putBack: @escaping () -> Void) async -> Bool? {
        let added = await account.addToZen(url, title: tab.title, in: space, essential: essential, id: id) != nil
        guard kept() else {
            if added, !(await account.removeFromZen(id)) {
                putBack()
                ActionFeedback.failed()
            }
            return nil
        }
        return added
    }

    /// Puts the page in a Zen folder, in Zen too. A pin it already had there moves into the folder.
    /// `saved`: what the folder held before, for a tab put back that has since gone on to another page.
    func addToFolder(_ tab: BrowserTab, folder: String, in space: ZenWorkspaces.Space, saved: ZenWorkspaces.Tab? = nil) {
        guard let url = saved?.url ?? tab.url else { return }
        let title = saved?.title ?? tab.title
        let id = AccountService.newRecordID()
        let oldPin = tab.zenPinID
        withAnimation(.snappy) { tab.joinZenFolder(as: id) }
        browser.save()
        Task {
            if await account.addToZen(url, title: title, in: space, essential: false, id: id, folderID: folder) != nil {
                if let oldPin { await account.removeFromZen(oldPin) }
            } else {
                restorePin(tab, to: oldPin)
            }
            await account.sync()
        }
    }

    /// A new Zen folder with this page in it, in Zen too.
    func createFolder(named name: String, with tab: BrowserTab, in space: ZenWorkspaces.Space) {
        guard let url = tab.url else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let tabID = AccountService.newRecordID()
        let oldPin = tab.zenPinID
        withAnimation(.snappy) { tab.joinZenFolder(as: tabID) }
        browser.save()
        Task {
            let created = await account.createZenFolder(id: AccountService.newRecordID(), named: trimmed.isEmpty ? String(localized: "Folder") : trimmed,
                                                        in: space, tabs: [(tabID, url, tab.title)])
            if created {
                if let oldPin { await account.removeFromZen(oldPin) }
            } else {
                restorePin(tab, to: oldPin)
            }
            await account.sync()
        }
    }

    /// Takes the page out of its Zen folder, in Zen too, where the tab closes. It stays open here.
    func removeFromFolder(_ tab: BrowserTab) {
        guard let id = tab.zenPinID else { return }
        withAnimation(.snappy) { restorePin(tab, to: nil) }
        Task {
            // Kept in the folder if Zen still has it, so the two don't disagree.
            if !(await account.removeFromZen(id)) {
                tab.joinZenFolder(as: id)
                browser.save()
            }
            await account.sync()
        }
    }

    /// A folder named in the New Folder alert: in Zen for a workspace's tab, on this iPhone for its own tabs.
    func newFolder(named name: String, with tab: BrowserTab, in space: ZenWorkspaces.Space?) {
        if let space {
            createFolder(named: name, with: tab, in: space)
        } else if tab.spaceID == nil {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            withAnimation(.snappy) { browser.createLocalFolder(named: trimmed.isEmpty ? String(localized: "Folder") : trimmed, with: tab) }
        }
    }

    /// What the New Folder alert says about where the folder lives.
    static func newFolderNote(for tab: BrowserTab?) -> String {
        tab?.spaceID == nil ? String(localized: "Only on this iPhone. Move it into a Zen workspace later from its menu.")
            : String(localized: "The folder appears in Zen too, with this page in it.")
    }

    /// A folder of this iPhone's tabs becomes a Zen folder in `space`, its tabs moving with it. Back as it
    /// was if Zen doesn't take it.
    func moveLocalFolder(_ folder: LocalFolder.ID, to space: ZenWorkspaces.Space) {
        let moving = browser.tabs(in: nil).filter { $0.localFolderID == folder && $0.url != nil }
        guard !moving.isEmpty, let (detached, index) = browser.detachLocalFolder(folder) else { return }
        let ids = moving.map { _ in AccountService.newRecordID() }
        let pinned = moving.map(\.isPinned)
        withAnimation(.snappy) {
            for (tab, id) in zip(moving, ids) {
                tab.localFolderID = nil
                tab.move(to: space.id)
                tab.joinZenFolder(as: id)
            }
            browser.space = space.id
        }
        browser.save()
        let records = zip(moving, ids).compactMap { tab, id in tab.url.map { (id, $0, tab.title) } }
        Task {
            if !(await account.createZenFolder(id: AccountService.newRecordID(), named: detached.name, in: space, tabs: records)) {
                // All of them before anything is saved: saving drops a folder that has no tabs yet.
                for (tab, wasPinned) in zip(moving, pinned) {
                    tab.leaveZenFolder()
                    tab.isPinned = wasPinned
                    tab.move(to: nil)
                    tab.localFolderID = detached.id
                }
                withAnimation(.snappy) {
                    browser.restoreLocalFolder(detached, at: index)
                    if browser.space == space.id, browser.defaultSpace == nil { browser.space = nil }
                }
                ActionFeedback.failed()
            }
            await account.sync()
        }
    }

    /// Pins at the front of the deck. In a Zen workspace the tab is pinned in that workspace in Zen too,
    /// and unpinning unpins it there.
    func togglePin(_ tab: BrowserTab) {
        let pin = !tab.isPinned
        withAnimation(.snappy) { browser.setPinned(pin, tab) }
        if pin, let url = tab.url, let space = zenSpace(of: tab) {
            // Zen may still have it, from an unpin that never got there.
            if let id = tab.zenPinID, account.zenWorkspaces?.tileIDs.contains(id) == true { return ActionFeedback.show(.pinned) }
            // Before the upload, so an unpin meanwhile knows what to remove.
            let id = AccountService.newRecordID()
            tab.zenPinID = id
            browser.save()
            Task {
                switch await upload(url, of: tab, id: id, in: space, essential: false, kept: { tab.zenPinID == id }, putBack: {
                    guard tab.zenPinID == nil, !tab.isPinned else { return }
                    tab.zenPinID = id
                    withAnimation(.snappy) { browser.setPinned(true, tab) }
                }) {
                case true?: ActionFeedback.show(.pinned)
                case false?:
                    tab.zenPinID = nil
                    withAnimation(.snappy) { browser.setPinned(false, tab) }
                    ActionFeedback.failed()
                case nil: break
                }
                browser.save()
                await account.sync()
            }
        } else if !pin, let id = tab.zenPinID {
            tab.zenPinID = nil
            browser.save()
            Task {
                if await account.removeFromZen(id) {
                    ActionFeedback.show(.unpinned)
                } else {
                    // Zen still has it, if it ever did. Not over a pin made since.
                    if tab.zenPinID == nil, !tab.isPinned, !account.neverAdded.contains(id) {
                        tab.zenPinID = id
                        withAnimation(.snappy) { browser.setPinned(true, tab) }
                    }
                    ActionFeedback.failed()
                }
                browser.save()
                await account.sync()
            }
        } else {
            ActionFeedback.show(pin ? .pinned : .unpinned)
        }
    }

    /// Essentials are Zen's, so they need its sync. This iPhone's own tabs use the default container's.
    func offersEssentials(_ tab: BrowserTab) -> Bool {
        !tab.isPrivate && account.zenWorkspaces != nil && (tab.spaceID == nil || zenSpace(of: tab) != nil)
    }

    /// Adds the page to Zen's Essentials of the workspace's container, or takes it off again.
    func toggleEssential(_ tab: BrowserTab) {
        if let id = tab.zenEssentialID {
            tab.zenEssentialID = nil
            browser.save()
            Task {
                if await account.removeFromZen(id) {
                    ActionFeedback.show(.removedFromEssentials)
                } else {
                    if tab.zenEssentialID == nil, !account.neverAdded.contains(id) { tab.zenEssentialID = id }
                    ActionFeedback.failed()
                }
                browser.save()
                await account.sync()
            }
        } else if let url = tab.url, offersEssentials(tab) {
            // Before the upload: a second tap meanwhile takes it off again instead of adding another.
            let id = AccountService.newRecordID()
            tab.zenEssentialID = id
            browser.save()
            Task {
                switch await upload(url, of: tab, id: id, in: zenSpace(of: tab), essential: true, kept: { tab.zenEssentialID == id }, putBack: {
                    if tab.zenEssentialID == nil { tab.zenEssentialID = id }
                }) {
                case true?: ActionFeedback.show(.addedToEssentials)
                case false?:
                    tab.zenEssentialID = nil
                    ActionFeedback.failed()
                case nil: break
                }
                browser.save()
                await account.sync()
            }
        }
    }

    private func zenSpace(of tab: BrowserTab) -> ZenWorkspaces.Space? {
        guard !tab.isPrivate else { return nil }
        return account.zenWorkspaces?.spaces.first { $0.id == tab.spaceID }
    }

    /// Closes a folder's tab for good: out of the folder in Zen too, not just unloaded.
    func closeAndRemoveFromFolder(_ tab: BrowserTab) {
        guard let id = tab.zenPinID else { return }
        let folder = browser.folder(of: tab)?.id
        let saved = zenSpace(of: tab)?.folders.first { $0.id == folder }?.tabs.first { $0.id == id }
        restorePin(tab, to: nil)
        withAnimation(.smooth(duration: 0.35)) { browser.close(tab, inPlace: true) }
        let removal = Task {
            let removed = await account.removeFromZen(id)
            if !removed { ActionFeedback.failed() }
            // Not waited for: Undo needs only the answer.
            Task { await account.sync() }
            return removed
        }
        if let folder { rejoinOnUndo(tab, as: id, saved: saved, folder: folder, after: removal) }
    }

    /// Undo puts a closed tab back in its folder, in Zen too where it had gone from it.
    private func rejoinOnUndo(_ tab: BrowserTab, as id: String, saved: ZenWorkspaces.Tab?, folder: String,
                              after removal: Task<Bool, Never>) {
        browser.onUndoClose(of: tab) {
            Task {
                let removed = await removal.value
                // Closed again meanwhile, it stays closed; the next Undo does this.
                guard browser.tabs.contains(where: { $0 === tab }) else {
                    return rejoinOnUndo(tab, as: id, saved: saved, folder: folder, after: removal)
                }
                // The folder may have been deleted since, or the tab pinned.
                guard tab.zenPinID == nil, let space = zenSpace(of: tab),
                      let home = space.folders.first(where: { $0.id == folder }) else { return }
                // Without `saved` it was added moments before, so the folder doesn't list it, though Zen has it.
                if !removed, saved == nil || home.tabs.contains(where: { $0.id == id }) {
                    withAnimation(.snappy) { _ = browser.rejoinZenFolder(tab, as: id) }
                } else {
                    addToFolder(tab, folder: folder, in: space, saved: saved)
                }
            }
        }
    }

    /// Deletes a Zen folder with its tabs, in Zen too, where they close. Opened ones stay here as ordinary tabs.
    func deleteZenFolder(_ folder: DeckFolder, in space: String) {
        guard let zen = account.zenWorkspaces?.spaces.first(where: { $0.id == space })?.folders
            .first(where: { $0.id == folder.id }) else { return }
        Task {
            if !(await account.removeFromZen([zen.id] + Set(zen.tabs.map(\.id) + zen.recordIDs))) { ActionFeedback.failed() }
            await account.sync()
        }
    }

    /// Deletes a folder of this iPhone's tabs and closes them.
    func deleteLocalFolder(_ folder: LocalFolder.ID) {
        withAnimation(.smooth(duration: 0.35)) {
            for tab in browser.tabs(in: nil) where tab.localFolderID == folder { browser.close(tab, inPlace: true) }
            browser.ungroup(folder)
        }
    }

    /// Back to what the tab was before a folder change: its own pin, or none.
    private func restorePin(_ tab: BrowserTab, to pin: String?) {
        tab.leaveZenFolder()
        tab.zenPinID = pin
        tab.isPinned = pin != nil
        browser.save()
    }
}

/// The same for this iPhone's own tabs, whose folders stay on this iPhone.
struct LocalFolderMenuItems: View {
    let tab: BrowserTab
    let browser: BrowserModel
    let onNewFolder: () -> Void

    var body: some View {
        if tab.localFolderID != nil {
            Button("Remove from Folder", systemImage: "folder.badge.minus") { browser.removeFromLocalFolder(tab) }
        } else {
            Menu("Add to Folder", systemImage: "folder.badge.plus") {
                ForEach(browser.localFolders) { folder in
                    Button(folder.name, systemImage: "folder") { browser.addToLocalFolder(tab, folder.id) }
                }
                Button("New Folder…", systemImage: "plus", action: onNewFolder)
            }
        }
    }
}

/// "Add to Folder" with the workspace's folders and New Folder, or "Remove from Folder" for a folder's tab.
struct FolderMenuItems: View {
    let tab: BrowserTab
    let space: ZenWorkspaces.Space
    let editor: ZenFolderEditor
    let onNewFolder: () -> Void

    var body: some View {
        if tab.fromZenFolder {
            Button("Remove from Folder", systemImage: "folder.badge.minus", role: .destructive) {
                editor.removeFromFolder(tab)
            }
        } else if tab.url != nil {
            Menu("Add to Folder", systemImage: "folder.badge.plus") {
                ForEach(space.folders) { folder in
                    Button(folder.name, systemImage: "folder") { editor.addToFolder(tab, folder: folder.id, in: space) }
                }
                Button("New Folder…", systemImage: "plus", action: onNewFolder)
            }
        }
    }
}

/// Zen's workspaces, in Zen's order: add, rename, reorder and delete, all reaching Zen on every computer.
struct WorkspacesSettingsView: View {
    @Environment(AccountService.self) private var account
    @Environment(BrowserModel.self) private var browser
    @State private var editing: WorkspaceEditor.Target?
    @State private var deleting: ZenWorkspaces.Space?
    @State private var failed = false
    /// A default picked while this iPhone has tabs of its own, waiting for the move to be confirmed.
    @State private var moving: ZenWorkspaces.Space?

    var body: some View {
        List {
            if let zen = account.zenWorkspaces {
                Section {
                    Picker("Default Workspace", selection: Binding(
                        get: { browser.defaultSpace },
                        set: { id in
                            let space = zen.spaces.first { $0.id == id }
                            if let space, !browser.tabs(in: nil).isEmpty { moving = space } else { browser.defaultWorkspace = id }
                        }
                    )) {
                        Text("None").tag(String?.none)
                        ForEach(zen.spaces) { space in
                            Text([space.icon, space.name].compactMap { $0 }.joined(separator: " ")).tag(Optional(space.id))
                        }
                    }
                    // On the row, so the question grows out of it; on the list it popped in at full size.
                    .confirmationDialog(moving.map { String(localized: "Move \(browser.tabs(in: nil).count) Tabs to \($0.name)?") } ?? "",
                                        isPresented: Binding(get: { moving != nil }, set: { if !$0 { moving = nil } }),
                                        titleVisibility: .visible, presenting: moving) { space in
                        Button("Move Tabs") { browser.defaultWorkspace = space.id }
                        Button("Cancel", role: .cancel) {}
                    } message: { _ in
                        Text("This iPhone's own tabs become tabs of the workspace. Picking None later doesn't move them back.")
                    }
                } footer: {
                    Text("Links from other apps and tabs sent from Zen open in this workspace, even with a private tab in front. It takes the place of this iPhone's own tabs; their pins come back when you pick None.")
                }
                Section {
                    ForEach(zen.spaces) { space in
                        Button { editing = .rename(space) } label: {
                            Label {
                                Text(space.name).foregroundStyle(.primary)
                            } icon: {
                                if let icon = space.icon { Text(icon) } else { Image(systemName: "square.grid.2x2") }
                            }
                        }
                        // Rows read as rows, not as accent-coloured buttons.
                        .tint(.primary)
                        // No full swipe and no destructive role: either one animated the row away before the
                        // confirmation, and it came back once the alert showed.
                        .swipeActions(allowsFullSwipe: false) {
                            if zen.spaces.count > 1 {
                                Button("Delete", systemImage: "trash") { deleting = space }
                                    .tint(.red)
                            }
                        }
                    }
                    .onMove { from, to in
                        var ids = zen.spaces.map(\.id)
                        ids.move(fromOffsets: from, toOffset: to)
                        Task { if !(await account.reorderZenSpaces(ids)) { failed = true } }
                    }
                } footer: {
                    Text("These are your Zen workspaces. Changes here reach Zen on your computers too.")
                }
            } else {
                Section {
                    Text("Turn on Zen Workspaces under Sync to see and edit them here.").foregroundStyle(.secondary)
                }
            }
            DevicesSection()
        }
        // Rows come and go as Zen's records change, which happens outside any animation.
        .animation(.default, value: account.zenWorkspaces?.spaces.map(\.id))
        .navigationTitle("Workspaces")
        // Inline like the settings it opens from: a large title, shown first on a fresh path, sat over the list.
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if account.zenWorkspaces != nil {
                EditButton()
                Button("New Workspace", systemImage: "plus") { editing = .new }
            }
        }
        .sheet(item: $editing) { target in
            WorkspaceEditor(target: target) { deleting = $0 }
        }
        .alert(deleting.map { String(localized: "Delete \($0.name)?") } ?? String(localized: "Delete Workspace?"), isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { space in
            Button("Delete", role: .destructive) {
                Task { if !(await account.deleteZenSpace(space.id)) { failed = true } }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Zen asks you to confirm on your computer, then closes the workspace's tabs there.")
        }
        .alert("Couldn't Reach Zen", isPresented: $failed) {
            Button("OK") {}
        } message: {
            Text("The change didn't reach Zen's sync server, so nothing changed. Try again.")
        }
    }
}

/// Name and emoji for a new Zen workspace, or for one being renamed.
private struct WorkspaceEditor: View {
    enum Target: Identifiable {
        case new
        case rename(ZenWorkspaces.Space)
        var id: String {
            switch self {
            case .new: "new"
            case .rename(let space): space.id
            }
        }
    }

    let target: Target
    let onDelete: (ZenWorkspaces.Space) -> Void
    @Environment(AccountService.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var emoji = ""
    @State private var saving = false
    @State private var failed = false
    @FocusState private var nameFocused: Bool

    private var renaming: ZenWorkspaces.Space? {
        if case .rename(let space) = target { space } else { nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .focused($nameFocused)
                    TextField("Emoji", text: $emoji)
                        // One symbol, the last typed: Zen shows a single icon.
                        .onChange(of: emoji) { if emoji.count > 1 { emoji = String(emoji.suffix(1)) } }
                }
                if failed {
                    Text("Couldn't reach Zen's sync server. Try again.").foregroundStyle(.red)
                }
                if let space = renaming, (account.zenWorkspaces?.spaces.count ?? 0) > 1 {
                    Section {
                        Button("Delete Workspace", role: .destructive) {
                            dismiss()
                            onDelete(space)
                        }
                    }
                }
            }
            .navigationTitle(renaming == nil ? "New Workspace" : "Edit Workspace")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(renaming == nil ? "Add" : "Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                }
            }
            .onAppear {
                name = renaming?.name ?? ""
                emoji = renaming?.icon ?? ""
                if renaming == nil { nameFocused = true }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        saving = true
        failed = false
        Task {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            let icon = emoji.isEmpty ? nil : emoji
            let done = if let space = renaming {
                // Zen's own icons don't show here, so an untouched field must not replace one.
                await account.renameZenSpace(space.id, to: trimmed, icon: emoji == (space.icon ?? "") ? nil : emoji)
            } else {
                await account.createZenSpace(named: trimmed, icon: icon)
            }
            if done {
                dismiss()
                await account.sync()
            } else {
                failed = true
                saving = false
            }
        }
    }
}

/// Other devices' open tabs, each a page of the switcher like a workspace; one switched off is left out.
private struct DevicesSection: View {
    @Environment(AccountService.self) private var account
    @AppStorage(SettingsKey.syncTabs) private var syncTabs = true

    var body: some View {
        if syncTabs, !account.remoteClients.isEmpty {
            Section {
                ForEach(account.remoteClients, id: \.clientId) { client in
                    Toggle(isOn: Binding(
                        get: { !account.hiddenDevices.contains(client.clientId) },
                        set: { account.setTabsShown($0, for: client.clientId) }
                    )) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(NewTabView.shortName(client.clientName))
                                Text("\(client.remoteTabs.count) tabs, synced \(Date(timeIntervalSince1970: Double(client.lastModified) / 1000), format: .relative(presentation: .named))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: client.deviceType == .mobile ? "smartphone" : "laptopcomputer")
                        }
                    }
                }
            } header: {
                Text("Devices")
            } footer: {
                Text("Tabs from your other devices show in the switcher, beside the workspaces. A device that hasn't synced for two weeks stays hidden even when switched on.")
            }
        }
    }
}
