import AVFoundation
import SwiftUI
import MozillaAppServices
import UIKit.UIGestureRecognizerSubclass

/// Search field with the engine's suggestions, and matches from open tabs here, in Zen, on other
/// devices and in history.
struct NewTabView: View {
    /// A new tab carries the workspace it was asked in. Read live, Return lost Private: hiding the keyboard
    /// closes the sheet and resets the deck first.
    enum Mode: Equatable, Identifiable {
        case newTab(space: String?)
        case edit
        /// One id for every new-tab request, so a request while the sheet is up switches it in place.
        var id: String { self == .edit ? "edit" : "newTab" }
    }

    /// Bar: the field in the bar's place. Panel: a card riding on the keyboard. Neither presents a sheet,
    /// so the keyboard rises at once.
    enum Layout { case sheet, bar, panel }

    let mode: Mode
    var layout = Layout.sheet
    /// The panel steps the page back behind it, as the sheet does.
    var recedes = false
    /// Called after a tab was opened or switched to, as opposed to cancelling.
    let onOpen: () -> Void
    /// Hides this screen, opened or cancelled.
    let dismiss: () -> Void

    @Environment(BrowserModel.self) private var browser
    @Environment(AccountService.self) private var account
    @Environment(\.sheetsCentered) private var centered
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.searchEngine) private var engine = SearchEngine.duckDuckGo
    @AppStorage(SettingsKey.searchSites) private var sites = SearchSites.initial
    @AppStorage(SettingsKey.searchSuggestions) private var suggestionsEnabled = true
    @AppStorage(SettingsKey.historySuggestions) private var historyEnabled = true
    @AppStorage(SettingsKey.intelligenceSearch) private var intelligenceSearchEnabled = true
    @AppStorage(SettingsKey.newTabStyle) private var newTabStyle = NewTabStyle.sheet
    @State private var query = ""
    @State private var voice = VoiceSearch()
    /// Listening starts once the field is being edited: the keyboard's language is known then.
    @State private var voicePending = false
    /// The engine a typed keyword picked; the keyword leaves the text, as Chrome's search chip does.
    @State private var chip: SearchSite?
    /// Set when the chip is removed, so "b 52" can be searched as typed until the field is cleared.
    @State private var keywordsOff = false
    @State private var suggestions: [String] = []
    /// The engine the shown suggestions came from: kept while new ones load, they mustn't pass for another's.
    @State private var suggestionsSource = ""
    @State private var historyMatches: [HistoryStore.Entry] = []
    /// Found per keystroke, not per render: thousands of synced bookmarks made each frame filter them all.
    @State private var bookmarkMatches: [Bookmark] = []
    /// The rest of a visited site's address the query starts, shown after the typed text; Go opens it.
    @State private var autofill: HistoryStore.Completion?
    @State private var showSignIn = false
    @FocusState private var focused: Bool
    @State private var expanded = false
    @State private var rising = false
    @State private var detent = Self.low
    /// The search in the bar is closing: the keyboard takes the field down before the bar comes back.
    @State private var leaving = false
    /// An on-screen keyboard is on its way down, so its hiding ends the search, not the fallback timer.
    @State private var keyboardHiding = false
    @State private var keyboardUp = false
    /// Where the bar's row starts on screen, past any side inset, for lining the field up with the page bar.
    @State private var inlineBarX: CGFloat = 0
    /// The fallbacks for a closing whose keyboard says nothing.
    @State private var closing: Task<Void, Never>?
    /// A sheet from the start page is up: it takes the field's focus, which is no reason to end the search.
    @State private var startPageCovered = false
    /// Drops when a drag of the panel by its field ends or the system takes it away.
    @GestureState private var fieldDragged = false
    /// The user took a letter back or typed a space: the completion is refused until they type on.
    @State private var completionRefused = false
    /// How far a finger has pulled the panel down; the keyboard stays until it lets go.
    @State private var panelDrag: CGFloat = 0
    /// Risen on arrival, except at launch, not on the keyboard's show notice: a hardware keyboard shows none.
    @State private var panelUp = false
    /// `recedes` as it was on the way up: a page shown later, opened from the deck, would get a frozen picture over it.
    @State private var panelRecedes = false

    private var inline: Bool { layout == .bar }
    /// No sheet closes it from outside: it closes itself, going down with the keyboard.
    private var overlaid: Bool { layout != .sheet }
    /// The page the search opened over, if any.
    @State private var openedOn: URL?
    @State private var canPaste = false

    private var deckSpace: String? {
        if case .newTab(let space) = mode { space } else { nil }
    }
    private static let low = PresentationDetent.fraction(0.32)
    private static let tall = PresentationDetent.custom(TallDetent.self)

    private struct Match: Identifiable {
        enum Kind {
            case tab(BrowserTab)
            case zen(space: String, name: String)
            case device(name: String, mobile: Bool)
            case bookmark
            case history
        }

        var id: String { url.absoluteString }
        let title: String
        let url: URL
        let kind: Kind

        var symbol: String {
            switch kind {
            case .tab: "square.on.square"
            case .zen: "rectangle.stack"
            case .device(_, let mobile): mobile ? "iphone" : "laptopcomputer"
            case .bookmark: "bookmark"
            case .history: "clock"
            }
        }

        var place: String {
            switch kind {
            case .tab: String(localized: "Open Tab")
            case .zen(_, let name): name
            case .device(let name, _): name
            case .bookmark: String(localized: "Bookmarks")
            case .history: String(localized: "History")
            }
        }
    }

    var body: some View {
        presented(content)
        .task {
            if mode == .edit {
                query = browser.selected.url?.absoluteString ?? ""
                openedOn = browser.selected.url
            }
            // Its own task: closing this sheet cancels `.task`, which aborted the workspace fetch.
            Task { await account.sync() }
        }
        .task(id: query) { await loadSuggestions() }
        .onChange(of: browser.voiceRequested, initial: true) { takeVoiceRequest() }
        .onChange(of: voice.text) { if voice.isOn { query = voice.text } }
        // Nothing heard: what is typed next may start with a keyword.
        .onChange(of: voice.isOn) { if !voice.isOn, query.isEmpty { keywordsOff = false } }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) {
            voice.field = $0.object as? UITextField
            if voicePending { startVoice() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UITextInputMode.currentInputModeDidChangeNotification)) { _ in
            voice.keyboardChanged()
        }
        // Page audio may go on in the background, so the microphone would too.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in stopVoice() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in voice.stop() }
        // Any way of closing drops the keyboard first.
        .onChange(of: focused) { if !focused { stopVoice() } }
        .onDisappear { stopVoice() }
        // The cover took the keyboard, or kept it from coming. In a sheet, results are left as they were.
        .onChange(of: LockWindow.isShown) {
            if !covered, !leaving, layout != .sheet || query.isEmpty { focused = true }
        }
        // The words would still open in the regular tab they were asked for.
        .onChange(of: isPrivate) { if isPrivate { stopVoice() } }
        .onChange(of: query) { old, text in
            // Typing over the page's own address is no deletion, though "h" is also how it began.
            completionRefused = text.hasSuffix(" ")
                || (text.count < old.count && old.hasPrefix(text) && (text.count == old.count - 1 || old != browser.selected.url?.absoluteString))
            if completionRefused { autofill = nil }
            // Typed over: the user has taken it from here.
            if voice.isOn, text != voice.text { voice.stop() }
            if text.isEmpty, !voice.isOn { keywordsOff = false }
            guard chip == nil, !keywordsOff, let (site, rest) = sites.keyword(in: text) else { return }
            chip = site
            query = rest
        }
        .sheet(isPresented: $showSignIn) { SignInView() }
    }

    @ViewBuilder private func presented(_ content: some View) -> some View {
        if layout == .panel {
            selfClosing(panel(content))
        } else if inline {
            selfClosing(content
                // Opaque only where it draws something: over a blank tab's own start page it lets that through.
                // Under the keyboard too: its translucent edge showed the page through.
                .background {
                    Color(.systemGroupedBackground).opacity(!showsStartPage || !coversStartPage ? 1 : 0).ignoresSafeArea()
                }
                .opacity(leaving ? 0 : 1)
                .animation(.easeOut(duration: 0.25), value: leaving)
                // Not allowsHitTesting: turning it off wraps the content in a new view, and that move, caught in the
                // keyboard's animation, dropped the start page and slid it back.
                .overlay { if leaving { Color.clear.contentShape(.rect).ignoresSafeArea(edges: .top) } }
                .safeAreaInset(edge: .bottom) { inlineBar })
        } else {
            sheetContent(content)
        }
    }

    /// Without a sheet to close it, the search follows its keyboard: focused on arrival, ended when it goes.
    private func selfClosing(_ content: some View) -> some View {
        content
                .onAppear {
                    // Under the app lock the keyboard would sit above it and type into the hidden field.
                    if !LockWindow.isShown { focused = true }
                }
                // A keyboard put away ends the search, as in Safari.
                .onChange(of: focused) { if !focused, !covered { close() } }
                .onChange(of: covered) {
                    guard !covered else { return }
                    Task {
                        // The leaving sheet would take the focus with it.
                        try? await Task.sleep(for: .milliseconds(400))
                        if !covered, !leaving { focused = true }
                    }
                }
                .onDisappear { closing?.cancel() }
                // A tile on a blank tab's start page opened something: the field rides down. Another tab: at once.
                .onChange(of: browser.selected.url) { old, _ in if old == nil { close() } }
                .onChange(of: browser.selectedID) { dismiss() }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                    keyboardUp = true
                    risePanel()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                    // Nothing the body reads changes here, so the field is left to ride the keyboard's own animation.
                    keyboardHiding = true
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
                    if leaving { dismiss() }
                }
    }

    private func sheetContent(_ content: some View) -> some View {
            content
            // While the sheet rises the finger's drag stops scrolling: both at once moved the content twice.
            .scrollDisabled(rising)
            // At the top of the sheet: what's below scrolls under the keyboard.
            .safeAreaBar(edge: .top) { searchBar }
            // One height at a time: low, then after a pull up only the full one, so a swipe down from
            // there closes rather than stopping half-way. Two from the start made the keyboard lift it to full.
            .presentationDetents(centered ? [.large] : expanded ? [Self.tall] : [Self.low],
                                 selection: centered ? .constant(.large) : $detent)
            // A swipe down on a sheet with a keyboard only drops the keyboard; closing with it makes one motion.
            .background(SheetKeyboard(onRevive: reset) {
                guard !rising else { return }
                dismiss()
            })
    }

    /// A card on the keyboard, field at its foot, over the dimmed page: no sheet to present.
    private func panel(_ content: some View) -> some View {
        GeometryReader { geo in
            let low = min(geo.size.height * 0.45, 300)
            let height = min(low, max(0, geo.size.height - 76))
            let shown = panelUp && !leaving
            content
                .gesture(PanelPull(changed: { panelDrag = $0 }, ended: endPanelDrag))
                // Bars, not a stack: rows blur under the field as under every system bar.
                .safeAreaBar(edge: .top) { Color.clear.frame(height: 28) }
                // A blur alone left white cards cut sharp at the top: they fade out there too.
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 28)
                        Color.black
                    }
                    // Stopping at the field, it cut the rows there in a straight line.
                    .ignoresSafeArea(edges: .bottom)
                }
                .safeAreaBar(edge: .bottom) { panelField }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .frame(height: height + 100)
            // To the glass's own corners: a plain clip let scrolled rows out past them.
            .clipShape(.rect(cornerRadius: 32, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 32, style: .continuous))
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
            // Up from below the screen beside the keyboard, and back down with it.
            .offset(y: shown ? panelDrag : geo.size.height)
            .onAppear {
                if BrowserView.firstFrameShown { return risePanel() }
                // At launch, with the keyboard: iOS is slow to bring its first one, and a panel already
                // rising froze, then jumped. A hardware keyboard shows none.
                Task {
                    try? await Task.sleep(for: .milliseconds(800))
                    risePanel()
                }
            }
            .animation(.smooth(duration: 0.3), value: leaving)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background {
                Color.black.opacity(shown ? 0.3 : 0)
                    .animation(.easeOut(duration: 0.25), value: shown)
                    .contentShape(.rect)
                    .ignoresSafeArea()
                    // Not while a launch waits for the keyboard: a tap on the page called off a search not yet seen.
                    .onTapGesture { if panelUp { close() } }
                    .accessibilityLabel("Close Search")
                    .accessibilityAddTraits(.isButton)
            }
            // Under the dimming.
            .background {
                if panelRecedes {
                    // Back in place as the panel is pulled down: all the way at the panel's full height.
                    PanelRecess(progress: shown ? 1 - min(1, panelDrag / (height + 80)) : 0, tracking: shown && panelDrag > 0)
                        .ignoresSafeArea()
                }
            }
        }
        // On the whole overlay, as a sheet is: VoiceOver stays out of the page behind, and the scrub closes it.
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private func risePanel() {
        guard layout == .panel, !panelUp, !leaving else { return }
        // Locked, the picture would be of the lock.
        panelRecedes = recedes && !LockWindow.isShown
        withAnimation(.smooth(duration: 0.35)) { panelUp = true }
    }

    private var panelField: some View {
        HStack(spacing: 12) {
            searchField
                .padding(.horizontal, 16)
                .frame(height: 48)
                .glassEffect(.regular.interactive(), in: .capsule)
            Button("Cancel", action: close)
                .foregroundStyle(.primary)
        }
        .padding(12)
        .contentShape(.rect)
        // Only a drag down; letting go short of the line, or flicking back, leaves it all as it was. High
        // priority, or the field and Cancel kept the touch; taps still reach them. Global: measured in the
        // moving row, the drag cancelled itself out.
        .highPriorityGesture(DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($fieldDragged) { _, dragged, _ in dragged = true }
            .onChanged { panelDrag = max(0, $0.translation.height) }
            .onEnded { endPanelDrag($0.translation.height, predicted: $0.predictedEndTranslation.height) })
        // Taken away by the system, the drag never reaches onEnded, and the panel hung part-way down.
        .onChange(of: fieldDragged) { if !fieldDragged, panelDrag != 0 { endPanelDrag(0, predicted: 0) } }
    }

    private var covered: Bool { startPageCovered || showSignIn || LockWindow.isShown }

    private func endPanelDrag(_ translation: CGFloat, predicted: CGFloat) {
        if translation > 110 || predicted > 260 { close() }
        withAnimation(.smooth(duration: 0.3)) { panelDrag = 0 }
    }

    /// The tab's own start page is behind: a blank tab in start-page mode.
    private var coversStartPage: Bool {
        newTabStyle == .page && browser.selected.url == nil
    }

    /// The field in the bar's place, with Cancel where the tabs button was, as Safari's bar while editing.
    private var inlineBar: some View {
        HStack(spacing: 12) {
            searchField
                .padding(.trailing, 16)
                .frame(height: 48)
                .overlay { landingHost }
                .glassEffect(.regular.interactive(), in: .capsule)
            Button(action: close) {
                // Riding down, the cross turns into the tabs button it lands on, so the bar's swap shows nothing.
                ZStack {
                    Image(systemName: "xmark")
                        .font(.body.weight(.medium))
                        .modifier(Morph(shown: !leaving))
                    TabCountGlyph(count: browser.tabs(in: browser.selected.spaceID).count)
                        .modifier(Morph(shown: leaving))
                }
                .frame(width: 48, height: 48)
            }
            .accessibilityLabel("Cancel")
            .foregroundStyle(.primary)
            // Not interactive: its pressed glow lasted the ride down and vanished at the swap to the bar.
            .glassEffect(.regular, in: .circle)
        }
        // On the way down the field's edge moves to the bar capsule's, beside back and forward.
        .animation(.smooth(duration: 0.3)) { $0.padding(.leading, landingLead) }
        .padding(.trailing, 16)
        .padding(.top, 8)
        // A gap above the keyboard, at the bottom exactly where the bar sits. Opens with the keyboard's show notice
        // (on focus it hopped first) and closes with the focus, as the field rides down.
        .padding(.bottom, keyboardUp && !leaving ? 8 : 0)
        // Riding down, a tap on the field focused it again with its text already faded out.
        .overlay { if leaving { Color.clear.contentShape(.rect) } }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { inlineBarX = $0 }
    }

    /// Landing on a page's bar: on the way down the field's address turns into the bar's host and menu,
    /// so the swap to the bar changes nothing.
    private var landsOnPage: Bool {
        leaving && editsPage
    }

    /// Opened over a page, not a blank tab: a blank tab given an address mid-ride has no host in the bar yet.
    private var editsPage: Bool {
        inline && openedOn != nil
    }

    private var landingLead: CGFloat {
        guard landsOnPage, let capsule = browser.barCapsuleFrame else { return 16 }
        return max(16, capsule.minX - inlineBarX)
    }

    /// The bar's host label, drawn where the bar has it.
    @ViewBuilder private var landingHost: some View {
        if editsPage, let host = browser.selected.url?.displayHost, let bar = browser.barHostFrame {
            GeometryReader { field in
                HStack(spacing: 6) {
                    if isPrivate { PrivateMark() }
                    Text(host).minimumScaleFactor(0.8).truncationMode(.head)
                    if isPrivate { PrivateMark().hidden() }
                }
                .lineLimit(1)
                .frame(width: bar.width)
                .position(x: bar.midX - field.frame(in: .global).minX, y: field.size.height / 2)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .modifier(Morph(shown: landsOnPage, scales: false))
        }
    }

    /// After a switch to an open tab: the root closes a sheet only once the page has grown over it.
    private func closeInline() {
        if overlaid { close() }
    }

    /// In the bar, the keyboard carries the field back down first, as in Safari: removed at once, field and
    /// keyboard vanished in one frame.
    private func close() {
        guard overlaid else { return dismiss() }
        // Dropping focus below calls back here.
        guard !leaving else { return }
        leaving = true
        // Only a hide this close starts counts: one from earlier (a keyboard attached mid-edit) would block the fallback.
        keyboardHiding = false
        focused = false
        // A hardware keyboard shows none, so no hiding is reported. With one riding down, slowed animations
        // outlasted 600 ms and the bar came back under the moving field.
        closing = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            if !keyboardHiding { return dismiss() }
            // Interrupted on its way down, a keyboard may never report it is gone, and the search kept taking the taps.
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { dismiss() }
        }
    }

    private var content: some View {
        // The start page until something is typed, as in Safari; typing switches to matches. Both stay
        // mounted: swapping them dropped the keyboard on the first letter.
        ZStack {
            results
            .padding(.top, 8)
            .shown(!showsStartPage)
            StartPage(spaceID: newTabSpace, onPullUp: expand, onOpen: { open($0) }, onOpenPin: { pin in
                // An open one: the page under this screen slides over to it. The root closes a sheet itself.
                if browser.switchBack(to: browser.tab(for: pin), leaving: mode == .edit ? browser.selected : nil) { return closeInline() }
                browser.open(pin, replacing: mode == .edit ? browser.selected : nil)
                onOpen()
                close()
            }, onOpenTile: { id, url, frame in
                // An open one grows out of its tile, over a sheet: the root closes the sheet once the page covers it.
                if browser.switchBack(to: browser.tab(forTile: id), leaving: mode == .edit ? browser.selected : nil, from: frame) {
                    return closeInline()
                }
                open(url)
                browser.tie(browser.selected, toTile: id)
            }, onCovered: { startPageCovered = $0 })
            // Over the start page itself, the sheet would repeat it.
            .shown(showsStartPage && !coversStartPage)
        }
    }

    /// A request while this sheet was closing brings it back; it starts as a new one would.
    private func reset() {
        if mode == .edit { openedOn = browser.selected.url }
        query = mode == .edit ? browser.selected.url?.absoluteString ?? "" : ""
        expanded = false
        rising = false
        detent = Self.low
    }

    /// The Zen workspace a new tab opens in: the deck's, when it is one.
    private var zenSpace: String? {
        guard mode != .edit, let space = deckSpace,
              account.zenWorkspaces?.spaces.contains(where: { $0.id == space }) == true else { return nil }
        return space
    }

    private var results: some View {
        List {
            // Own insets in the panel, as the start page's: on iOS 27.4 the system's ran rows to its right edge.
            resultRows
                .listRowInsets(.horizontal, layout == .panel ? 20 : nil)
                // The insets leave the separator where the system had it.
                .alignmentGuide(.listRowSeparatorTrailing) { $0.width }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // Scrolling keeps the keyboard; the sheet's own swipe down closes both.
        .scrollDismissesKeyboard(.never)
        // Any pull up once past the top, not only the first: back at the low height the list stays scrolled.
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: {
            if $1 > $0, $1 > 40 { expand() }
        }
    }

    @ViewBuilder private var resultRows: some View {
        // A keyword search on top, picked out as Go's target, in place of the completed address.
        if let quick = quickSearch {
            Button { open(target) } label: {
                ResultRow(symbol: "magnifyingglass", title: quick.query, detail: String(localized: "Search \(quick.site.title)"))
            }
            .foregroundStyle(.primary)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.primary.opacity(0.08).clipShape(.rect(cornerRadius: 18, style: .continuous)))
        }
        // The completed address on top, picked out as Go's target, as Safari's Top Hit.
        if let autofill, !showsStartPage, chip == nil {
            Button { open(autofill.url) } label: {
                HStack(spacing: 12) {
                    SiteIcon(host: autofill.url.host(), size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(autofill.title ?? autofill.text).lineLimit(1)
                        Text(autofill.text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .foregroundStyle(.primary)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.primary.opacity(0.08).clipShape(.rect(cornerRadius: 18, style: .continuous)))
        }
        if offersIntelligenceSearch {
            Button(action: startIntelligenceSearch) {
                ResultRow(symbol: "sparkles", title: String(localized: "Intelligence Search"), detail: query)
            }
            .foregroundStyle(.primary)
            .listRowBackground(Color.clear)
        }
        if !suggestions.isEmpty, suggestionsSource == (chip?.id ?? engine.rawValue) {
            Section {
                header("\(chip?.title ?? engine.name) Suggestions")
                ForEach(suggestions, id: \.self) { text in
                    HStack(spacing: 12) {
                        Button { open(searchURL(for: text)) } label: {
                            ResultRow(symbol: "magnifyingglass", title: text)
                        }
                        // Into the field without searching, as in Safari: a start to keep typing from.
                        Button("Use \(text)", systemImage: "arrow.up.left.circle") { query = text }
                            .labelStyle(.iconOnly)
                            .imageScale(.large)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.primary)
                    .listRowBackground(Color.clear)
                }
            }
        }
        let found = matches
        if !found.isEmpty {
            Section {
                header("History and Tabs")
                ForEach(found) { match in
                    Button { select(match) } label: {
                        ResultRow(symbol: match.symbol, title: match.title,
                                  detail: [match.url.host(), match.place].compactMap { $0 }.joined(separator: " · "))
                    }
                    .foregroundStyle(.primary)
                    .listRowBackground(Color.clear)
                }
            }
        }
        if !account.isSignedIn {
            Button("Sign in to see tabs from Zen", systemImage: "person.crop.circle") { showSignIn = true }
                .listRowBackground(Color.clear)
        }
    }

    /// A row, not a section header: a plain list pins headers, and over the clear sheet they overlapped rows.
    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    private func takeVoiceRequest() {
        // The sheet of an address being edited may still be leaving.
        guard browser.voiceRequested, mode != .edit else { return }
        browser.voiceRequested = false
        voicePending = true
        if focused { startVoice() } else { focused = true }
    }

    private func stopVoice() {
        voicePending = false
        voice.stop()
    }

    private func startVoice() {
        voicePending = false
        guard UIApplication.shared.applicationState == .active, !LockWindow.isShown,
              // Never under another sheet, where nobody sees it listen.
              let field = voice.field, let top = PageDialog.topViewController(), field.isDescendant(of: top.view)
        else { return }
        // Spoken words are a search as heard, not a keyword and its query.
        (query, chip, keywordsOff) = ("", nil, true)
        voice.start {
            // The last words can come with the end, before `onChange` has put them in the field.
            query = voice.text
            if autofill?.text.lowercased().hasPrefix(query.lowercased()) != true { autofill = nil }
            open(target)
        }
    }

    /// What the empty field says while it listens, or why it can't.
    private var fieldPrompt: Text? {
        if let chip { return Text("Search \(chip.title)") }
        return switch voice.phase {
        case .preparing: Text("Getting ready…")
        case .listening, .finishing: Text("Listening…")
        case .failed(let reason): Text(reason)
        case .off: nil
        }
    }

    /// Restarting on every keystroke cancels the previous fetch; the pause debounces typing.
    /// The last answers stay until new ones replace them, as in Safari: cleared on each keystroke, the
    /// suggestions vanished until the network answered and everything below jumped up and back.
    private func loadSuggestions() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, text != browser.selected.url?.absoluteString else {
            (suggestions, historyMatches, bookmarkMatches, autofill) = ([], [], [], nil)
            return
        }
        // A completion the new text no longer starts would be drawn wrong; it goes at once.
        if let autofill, !autofill.text.lowercased().hasPrefix(text.lowercased()) { self.autofill = nil }
        // A keyword search goes to its own engine: history and address completion don't apply, its suggestions do.
        let site = chip
        bookmarkMatches = site == nil ? Bookmarks.shared.matches(text) : []
        if site != nil {
            (historyMatches, autofill) = ([], nil)
        } else if historyEnabled, !isPrivate {
            // The sheet's own privacy, not the tab behind it: a private new tab from a regular page showed history.
            let (matches, completion) = await Task.detached {
                (HistoryStore.shared?.search(text, limit: 4) ?? [], HistoryStore.shared?.autofill(text))
            }.value
            // A later keystroke has started its own lookup; this answer is out of date.
            guard !Task.isCancelled else { return }
            (historyMatches, autofill) = (matches, completionRefused ? nil : completion)
        } else {
            (historyMatches, autofill) = ([], nil)
        }
        guard suggestionsEnabled else { suggestions = []; return }
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled else { return }
        let result = if let site { await site.suggestions(for: text) } else { await engine.suggestions(for: text) }
        guard !Task.isCancelled else { return }
        // Four, as in Safari: six pushed the tab and history matches under the keyboard.
        (suggestions, suggestionsSource) = (Array(result.prefix(4)), site?.id ?? engine.rawValue)
    }

    /// A suggestion searches with the engine that gave it.
    private func searchURL(for text: String) -> URL? {
        guard let chip else { return engine.url(for: text) }
        return SearchEngine.url(fromTemplate: chip.template, query: text)
    }

    /// "wiki fir": the engine with that keyword, and what to search with it.
    private var quickSearch: (site: SearchSite, query: String)? {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let chip, !text.isEmpty else { return nil }
        return (chip, text)
    }

    /// Where Go leads: the chip's engine, else the completed address, else what was typed.
    private var target: URL? {
        if chip != nil {
            return quickSearch.flatMap { SearchEngine.url(fromTemplate: $0.site.template, query: $0.query) }
        }
        return autofill?.url ?? BrowserModel.url(from: query, engine: engine, keywords: !keywordsOff)
    }

    /// Until something is typed, as in Safari: the field is empty, or still holds the page's address.
    private var showsStartPage: Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || (mode == .edit && text == browser.selected.url?.absoluteString)
    }

    /// The workspace the page will open in, as `open` decides it.
    private var newTabSpace: String? {
        if mode == .edit { return browser.selected.spaceID }
        return zenSpace ?? deckSpace
    }

    /// A new tab opens in the deck's workspace; editing keeps the current tab's.
    private var isPrivate: Bool {
        mode == .edit ? browser.selected.isPrivate : deckSpace == BrowserModel.privateSpace
    }

    private var searchBar: some View {
        searchField
            .padding(.horizontal, 16)
            .frame(height: 52)
            .glassEffect(.regular.interactive(), in: .capsule)
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 4)
    }

    private var searchField: some View {
        // In the bar, laid out as the page bar's capsule: its icon in 44 pt, the text right after.
        HStack(spacing: inline ? 0 : nil) {
            // The chip takes the magnifier's place; the page bar's icon still lands in the 44 pt slot.
            ZStack(alignment: .leading) {
                if let chip {
                    HStack(spacing: 6) {
                        if isPrivate { PrivateMark() }
                        SearchChip(site: chip, fetchIcon: !isPrivate) {
                            // The keyword goes back as text, as in Chrome.
                            (query, self.chip, keywordsOff) = ("\(chip.keyword.trimmingCharacters(in: .whitespaces)) \(query)", nil, true)
                        }
                    }
                    .padding(.leading, inline ? 8 : 0)
                    .padding(.trailing, inline ? 6 : 0)
                    .modifier(Morph(shown: !landsOnPage, scales: false))
                    .transition(reduceMotion ? .opacity : .modifier(active: Pop(on: false), identity: Pop(on: true)))
                } else {
                    Group {
                        if voice.isOn {
                            Image(systemName: "waveform")
                                .symbolEffect(.variableColor.iterative, isActive: voice.phase == .listening && !reduceMotion)
                                .foregroundStyle(.tint)
                        } else if isPrivate {
                            PrivateMark()
                        } else {
                            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: inline ? 44 : nil)
                    .modifier(Morph(shown: !landsOnPage))
                    .transition(reduceMotion ? .opacity : .modifier(active: Pop(on: false), identity: Pop(on: true)))
                }
                if editsPage {
                    Image(systemName: "line.3.horizontal").frame(width: 44).modifier(Morph(shown: landsOnPage))
                }
            }
            Group {
                TextField("Search or enter address", text: $query, prompt: fieldPrompt)
                    .focused($focused)
                    .overlay(alignment: .leading) {
                        if let autofill, autofill.text.count >= query.count, chip == nil {
                            (Text(query).foregroundStyle(.clear)
                                + Text(autofill.text.dropFirst(query.count)).foregroundStyle(.tint)
                                // The site's name after the address, as Safari shows it.
                                + Text(autofill.title.map { " — \($0)" } ?? "").foregroundStyle(.secondary))
                                .lineLimit(1)
                                .allowsHitTesting(false)
                        }
                    }
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { open(target) }
                    // Like Safari, the current address starts selected, so typing replaces it. SwiftUI's
                    // TextSelection didn't apply on first focus; the UIKit field's range does.
                    .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) {
                        // Back from under a cover, an edited address stays as it was typed.
                        guard mode == .edit, query.isEmpty || query == openedOn?.absoluteString,
                              let field = $0.object as? UITextField else { return }
                        Task { field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument) }
                    }
                    // Zero spacing in the bar would run the text into Clear or Paste.
                    .padding(.trailing, inline ? 8 : 0)
                if voice.isOn {
                    Button("Stop Listening", systemImage: "stop.circle.fill") { voice.stop() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.tint)
                } else if !query.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") { (query, chip) = ("", nil) }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                } else if canPaste, chip == nil {
                    PasteAndGo(engine: engine) { open($0) }
                }
            }
            .modifier(Morph(shown: !landsOnPage, scales: false))
        }
        // The chip grows in from the left as the magnifier fades, and the text slides over to make room.
        .animation(.snappy(duration: 0.3), value: chip?.id)
        // Not read in the body: two pasteboard calls on every render of the empty field.
        .onAppear { canPaste = PasteAndGo.clipboardHasText }
        .onReceive(NotificationCenter.default.publisher(for: UIPasteboard.changedNotification)) { _ in
            canPaste = PasteAndGo.clipboardHasText
        }
    }

    /// Swaps the low height for the full one and moves there. UIKit does it in one animation: SwiftUI's
    /// own change snapped. SwiftUI's state catches up after, with the same height, so nothing moves then.
    private func expand() {
        // The panel keeps one height and scrolls; a pull down from the top closes it instead.
        if layout == .panel { return }
        // Once: each scroll step calls this, and restarting the animation stalled it short of the top.
        guard !inline, !centered, !expanded, !rising, let sheet = Self.topSheet() else { return }
        rising = true
        sheet.animateChanges {
            sheet.detents = [.custom(identifier: Self.tallID) { context in
                TallDetent.resolved = context.maximumDetentValue
                return context.maximumDetentValue
            }]
            sheet.selectedDetentIdentifier = Self.tallID
        }
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            expanded = true
            detent = Self.tall
            rising = false
        }
    }

    private static let tallID = UISheetPresentationController.Detent.Identifier("tall")

    private static func topSheet() -> UISheetPresentationController? {
        var controller = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = controller?.presentedViewController { controller = next }
        return controller?.sheetPresentationController
    }

    // MARK: - Data

    /// Open tabs here, in Zen and on other devices, then history; one row per address. In memory,
    /// a few hundred rows at most, so filtering on each keystroke costs well under a millisecond.
    private var matches: [Match] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !showsStartPage, !text.isEmpty else { return [] }
        var found: [Match] = []
        var seen = Set<String>()
        func add(_ title: String, _ url: URL?, _ kind: Match.Kind, filter: Bool = true) {
            guard let url, !filter || title.localizedCaseInsensitiveContains(text)
                    || url.absoluteString.localizedCaseInsensitiveContains(text),
                  seen.insert(url.absoluteString).inserted else { return }
            found.append(Match(title: title, url: url, kind: kind))
        }
        for tab in browser.tabs.reversed() where !tab.isPrivate { add(tab.title, tab.url, .tab(tab)) }
        let zen = account.zenWorkspaces
        for space in zen?.spaces ?? [] {
            for tab in (zen?.essentials(in: space) ?? []) + space.tabs + space.folders.flatMap(\.tabs) {
                add(tab.title, tab.url, .zen(space: space.id, name: space.name))
            }
        }
        for client in account.recentClients {
            let device = Match.Kind.device(name: Self.shortName(client.clientName), mobile: client.deviceType == .mobile)
            for tab in client.remoteTabs { add(tab.title, tab.urlHistory.first.flatMap(URL.init(string:)), device) }
        }
        // Tabs first, as in Safari, but never so many that history drops out.
        found = Array(found.prefix(8))
        for bookmark in bookmarkMatches { add(bookmark.title, bookmark.url, .bookmark, filter: false) }
        // Places matched these by its own rules, which a plain substring test would undo.
        for entry in historyMatches { add(entry.title, entry.url, .history, filter: false) }
        return found
    }

    private func select(_ match: Match) {
        switch match.kind {
        case .tab(let tab):
            browser.select(tab)
            onOpen()
            close()
        case .zen(let space, _) where mode != .edit && !isPrivate:
            browser.open(match.url, in: space)
            onOpen()
            close()
        default:
            open(match.url)
        }
    }

    /// A question, not an address, on an iPhone whose model is ready.
    private var offersIntelligenceSearch: Bool {
        intelligenceSearchEnabled && !showsStartPage && IntelligenceSearch.isAvailable && chip == nil
            && BrowserModel.url(from: query, engine: engine, keywords: !keywordsOff) == engine.url(for: query.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The search opens in a tab as any other does; the answer is read from its results.
    private func startIntelligenceSearch() {
        let question = query.trimmingCharacters(in: .whitespacesAndNewlines)
        open(engine.url(for: question))
        browser.intelligenceRequest = IntelligenceSearchRequest(question: question, tab: browser.selected)
    }

    private func open(_ url: URL?) {
        guard let url else { return }
        if mode == .edit {
            browser.selected.load(url)
        } else {
            browser.open(url, in: zenSpace ?? deckSpace)
        }
        onOpen()
        close()
    }

    /// "alexh's Zen on Alexanders-MacBook-Pro" -> "MacBook Pro"; "alexh's Zen on PC" -> "PC".
    static func shortName(_ clientName: String) -> String {
        MozillaAccount.shortDeviceName(clientName)
    }
}

/// Swaps one look for another as the field rides down to the bar: the outgoing one blurs away, and an icon
/// also shrinks.
private struct Morph: ViewModifier {
    let shown: Bool
    var scales = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(.smooth(duration: 0.3)) {
            $0.opacity(shown ? 1 : 0)
                .scaleEffect(shown || !scales || reduceMotion ? 1 : 0.5)
                .blur(radius: shown || reduceMotion ? 0 : 4)
        }
    }
}

/// Paste and Go: the system paste control reads the clipboard without the "Allow Paste" prompt a plain read
/// raises. One view for the field and the bar, so the swap between them shows nothing.
struct PasteAndGo: View {
    let engine: SearchEngine
    let go: (URL) -> Void
    @State private var drawn = false

    /// The clipboard holds text or a link. Asking prompts nothing; only the paste control reads it.
    static var clipboardHasText: Bool { UIPasteboard.general.hasStrings || UIPasteboard.general.hasURLs }

    var body: some View {
        PasteButton(payloadType: String.self) { strings in
            guard let text = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
                  let url = BrowserModel.url(from: text, engine: engine) else { return }
            Task { @MainActor in go(url) }
        }
        .labelStyle(.iconOnly)
        .buttonBorderShape(.circle)
        .tint(.secondary)
        // Its size before it reports one: laid out at zero for a frame, the copy below sat off to the side.
        .frame(minWidth: 41, minHeight: 34)
        // The control's first frames are a blank grey square, which blinked as a new tab's bar landed.
        .overlay {
            if !drawn {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGray), in: .capsule)
                    .allowsHitTesting(false)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            drawn = true
        }
    }
}

/// The search sheet's full height: the value UIKit resolved in `expand`, so the two hand over unseen.
/// SwiftUI's own maximum came out higher, and the sheet jumped when its state caught up.
private struct TallDetent: CustomPresentationDetent {
    nonisolated(unsafe) static var resolved: CGFloat?

    static func height(in context: Context) -> CGFloat? { resolved ?? context.maxDetentValue }
}

/// Reports a finger on the sheet from the moment it lands, before any drag is recognized.
final class SheetTouch: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { state = .began }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { state = .changed }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .ended }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .cancelled }
}

/// Stands in as the text field's delegate to refuse ending editing while `holds`; the rest goes to SwiftUI's.
private final class HeldFieldDelegate: NSObject, UITextFieldDelegate {
    private weak var original: (any UITextFieldDelegate)?
    private let holds: () -> Bool

    init(original: (any UITextFieldDelegate)?, holds: @escaping () -> Bool) {
        self.original = original
        self.holds = holds
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || original?.responds(to: selector) == true
    }

    override func forwardingTarget(for selector: Selector!) -> Any? { original }

    func textFieldShouldEndEditing(_ field: UITextField) -> Bool {
        return !holds() && original?.textFieldShouldEndEditing?(field) != false
    }
}

/// The chip's and the magnifier's way in and out: Morph's blur and scale, from the field's leading edge.
private struct Pop: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        content.opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.6, anchor: .leading)
            .blur(radius: on ? 0 : 4)
    }
}

/// The engine a keyword picked, in the field; a tap turns it back into text.
private struct SearchChip: View {
    let site: SearchSite
    let fetchIcon: Bool
    let remove: () -> Void

    var body: some View {
        Button(action: remove) {
            HStack(spacing: 4) {
                SiteIcon(host: site.host, size: 16, fetch: fetchIcon)
                // A long name of an added engine mustn't crowd out the query.
                Text(site.title).lineLimit(1).frame(maxWidth: 120)
                Image(systemName: "xmark").imageScale(.small).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .fixedSize()
        .accessibilityLabel(Text("Search \(site.title)"))
        .accessibilityHint(Text("Searches with the default engine instead"))
    }
}

/// A result as Safari lists them: what kind it is, its title, then where it is.
private struct ResultRow: View {
    let symbol: String
    let title: String
    var detail: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 30, height: 30)
                .background(.quaternary, in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(title.isEmpty ? String(localized: "Untitled") : title).lineLimit(1)
                if let detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

private extension View {
    /// Hides without removing, so state and focus around the view survive.
    func shown(_ visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}

/// Raises the keyboard with the sheet: focus set from SwiftUI was dropped mid-slide. Holds it while a finger
/// is on the sheet, as iOS drops it on any drag.
private struct SheetKeyboard: UIViewControllerRepresentable {
    let onRevive: () -> Void
    let onDrop: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller(onRevive: onRevive, onDrop: onDrop) }
    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onRevive = onRevive
        controller.onDrop = onDrop
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var onRevive: () -> Void
        var onDrop: () -> Void
        private var observers: [NSObjectProtocol] = []
        /// The keyboard rose in this appearance; one hiding before that belongs to the last.
        private var raised = false
        private var isDragged = false
        /// The keyboard left because of a drag whose outcome isn't known yet.
        private var droppedByDrag = false
        private var isDismissing = false
        private var isLeaving = false
        private var fieldDelegate: HeldFieldDelegate?
        private weak var field: UITextField?

        init(onRevive: @escaping () -> Void, onDrop: @escaping () -> Void) {
            self.onRevive = onRevive
            self.onDrop = onDrop
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        /// The sheet's own controller, the root of this one's parents.
        private var sheet: UIViewController {
            var root: UIViewController = self
            while let parent = root.parent { root = parent }
            return root
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            // Asked for again while closing, SwiftUI brings this same sheet back: each appearance starts afresh.
            if isLeaving { onRevive() }
            raised = false
            isLeaving = false
            isDismissing = false
            isDragged = false
            droppedByDrag = false
            // One run-loop pass after the sheet starts: in the same pass, sheet and keyboard layout held
            // the main thread for 110 ms; split, each costs about half. The keyboard still rises with the sheet.
            let field = Self.field(in: sheet.view)
            self.field = field
            // Under the app lock the keyboard would sit above it and type into the hidden field.
            if !LockWindow.isShown { DispatchQueue.main.async { field?.becomeFirstResponder() } }
            holdField()
            guard observers.isEmpty else { return }
            let touch = SheetTouch(target: self, action: #selector(touched))
            touch.cancelsTouchesInView = false
            touch.delaysTouchesEnded = false
            touch.delegate = self
            sheet.view.addGestureRecognizer(touch)
            observers.append(NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.raised = true }
            })
            // A drop nobody dragged for is reported, unless something covers the sheet or the app is leaving.
            observers.append(NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.sheet.presentedViewController == nil,
                          UIApplication.shared.applicationState == .active else { return }
                    // Going with a closing sheet: the finger may still count as down, so it isn't a stray drop.
                    guard !self.isLeaving, self.raised else { return }
                    if self.isDragged { self.droppedByDrag = true } else { self.onDrop() }
                }
            })
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let coordinator = transitionCoordinator, coordinator.isInteractive else {
                // Closing by a tap on a row, with the finger still counted as on the sheet.
                isLeaving = true
                Self.field(in: sheet.view)?.resignFirstResponder()
                return
            }
            isDismissing = true
            coordinator.notifyWhenInteractionChanges { [weak self] context in
                guard let self else { return }
                self.isDismissing = false
                if context.isCancelled {
                    self.raiseKeyboard()
                } else {
                    self.droppedByDrag = false
                    self.isLeaving = true
                    Self.field(in: self.sheet.view)?.resignFirstResponder()
                }
            }
        }

        /// Wraps SwiftUI's field delegate to refuse ending editing during a drag. Checked on every touch,
        /// so a delegate SwiftUI sets again is wrapped again rather than silently losing the hold.
        private func holdField() {
            guard let field, field.delegate !== fieldDelegate else { return }
            let held = HeldFieldDelegate(original: field.delegate) { [weak self] in
                self?.isDragged == true && self?.isLeaving == false
            }
            field.delegate = held
            fieldDelegate = held
        }

        @objc private func touched(_ touch: SheetTouch) {
            if touch.state == .began { holdField() }
            isDragged = touch.state == .began || touch.state == .changed
            // A drag UIKit never turned into a dismissal; one that it did reports through its transition.
            if !isDragged, !isDismissing { raiseKeyboard() }
        }

        private func raiseKeyboard() {
            guard droppedByDrag, !isLeaving else { return }
            droppedByDrag = false
            Self.field(in: sheet.view)?.becomeFirstResponder()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        deinit {
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
        }

        private static func field(in view: UIView) -> UITextField? {
            if let field = view as? UITextField { return field }
            for subview in view.subviews {
                if let field = field(in: subview) { return field }
            }
            return nil
        }
    }
}

/// A pull down on the panel's lists closes it, as on a sheet. It takes over only at a list's top, so
/// scrolling still works, and the list stops while the panel follows the finger.
private struct PanelPull: UIGestureRecognizerRepresentable {
    let changed: (CGFloat) -> Void
    let ended: (_ translation: CGFloat, _ predicted: CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let y = pan.translation(in: pan.view).y
        switch pan.state {
        case .began, .changed: changed(max(0, y))
        // A quarter second of the release speed, near what the field's drag predicts.
        case .ended: ended(y, y + pan.velocity(in: pan.view).y / 4)
        default: ended(0, 0)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let view = pan.view else { return false }
            let velocity = pan.velocity(in: view)
            guard velocity.y > abs(velocity.x) else { return false }
            // Every scroll view under the finger, not the nearest: a sideways row sits at its top inside a scrolled list.
            var scrolls: [UIScrollView] = []
            var hit = view.hitTest(pan.location(in: view), with: nil)
            while let current = hit, current !== view {
                if let scroll = current as? UIScrollView { scrolls.append(scroll) }
                hit = current.superview
            }
            guard scrolls.allSatisfy({ $0.contentOffset.y <= -$0.adjustedContentInset.top + 1 }) else { return false }
            // Turned off and on, a pan ends: the list springs back to its top and stays there.
            for scroll in scrolls {
                scroll.panGestureRecognizer.isEnabled = false
                scroll.panGestureRecognizer.isEnabled = true
            }
            return true
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// The page stepping back behind the search panel, as behind the sheet: a snapshot on Core Animation, whose
/// spring runs on while the main thread builds the keyboard. Numbers as in `ScreenRecess`.
private struct PanelRecess: UIViewRepresentable {
    /// 0 in place, 1 stepped back.
    let progress: CGFloat
    /// A finger moves it: no spring.
    let tracking: Bool

    func makeUIView(context: Context) -> RecessView { RecessView() }

    func updateUIView(_ view: RecessView, context: Context) {
        guard view.progress != progress else { return }
        view.progress = progress
        if tracking { view.apply() } else { UIView.animate(springDuration: 0.4, bounce: 0, animations: view.apply) }
        // Closing: the page may have changed under its picture, as one reloading after a launch does.
        if progress == 0, !tracking {
            UIView.animate(withDuration: 0.2, delay: 0.15) { view.alpha = 0 }
        }
    }

    final class RecessView: UIView {
        var progress: CGFloat = 0
        private let snapshot = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController?.view?
            .snapshotView(afterScreenUpdates: false)

        init() {
            super.init(frame: .zero)
            backgroundColor = .black
            isUserInteractionEnabled = false
            guard let snapshot else { return }
            snapshot.clipsToBounds = true
            snapshot.layer.cornerCurve = .continuous
            // Scaled about the bottom edge.
            snapshot.layer.anchorPoint = CGPoint(x: 0.5, y: 1)
            addSubview(snapshot)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func layoutSubviews() {
            super.layoutSubviews()
            snapshot?.bounds = bounds
            snapshot?.layer.position = CGPoint(x: bounds.midX, y: bounds.maxY)
        }

        func apply() {
            let scale = 1 - 0.08 * progress
            snapshot?.transform = CGAffineTransform(scaleX: scale, y: scale)
            snapshot?.layer.cornerRadius = 40 * progress
        }
    }
}
