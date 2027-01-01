import MozillaAppServices
import SwiftUI
import Translation

/// The page's actions and this site's settings in one sheet, opened from the bar's menu button or a
/// long press on the address. Built from system controls throughout.
struct PageSheet: View {
    enum Action {
        case find, reader, pin, essential, translate(Locale.Language), showOriginal, downloads, settings
        case send(Device)
        /// An add-on's popup, by the add-on's id.
        case openExtension(String)
    }

    let tab: BrowserTab
    let isTranslated: Bool
    let sendTargets: [Device]
    /// Zen is connected and the tab isn't private, so Zen's Essentials are on offer.
    var offersEssentials = false
    /// The chosen action; the caller runs it once the sheet is gone, so find and reader see the page.
    let onAction: (Action) -> Void

    @Environment(BrowserModel.self) private var browser
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sheetsCentered) private var centered
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var languages: [Locale.Language] = []
    @State private var confirmForget = false
    @State private var reloads = 0
    @State private var bookmarking = false
    @State private var detent = PresentationDetent.medium
    /// The sheet height that shows all the content.
    @State private var fit: CGFloat?
    /// Never full height: there iOS swaps the glass for an opaque background in one frame.
    private var top: PresentationDetent {
        fit.map { .height(min($0, Self.cap)) } ?? .fraction(0.9)
    }
    private static var cap: CGFloat {
        ((UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen.bounds.height ?? 800) * 0.9
    }
    /// Only at the sheet's last height: lower down every swipe up is the sheet's. iPad and an iPhone on its side
    /// have one height; VoiceOver can't scroll a locked list.
    private var scrolls: Bool {
        voiceOver || centered || heightClass == .compact || raised && fit.map { $0 > Self.cap } ?? true
    }
    /// Not `== top`: folding a Duo changes the cap, and the detent keeps the old height.
    private var raised: Bool { detent != .medium }
    private static let topRow = "top"
    @AppStorage(SettingsKey.translateTarget) private var targetID = ""
    @State private var pageLanguage: Locale.Language?
    @State private var languageChecked = false

    private var settings: SiteSettings { .shared }
    private var site: SiteSettings.Entry { settings.entry(for: tab.pageURL, isPrivate: tab.isPrivate) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { list in
                Form {
                    Section { actions }.id(Self.topRow)
                    Section {
                        // The translate glyph draws two tones by default; the other row icons are one.
                        translation.symbolRenderingMode(.monochrome)
                        Stepper(value: Binding(get: { site.zoom }, set: setZoom), in: 0.5...3, step: 0.1) {
                            LabeledContent("Page Zoom", value: site.zoom.formatted(.percent.precision(.fractionLength(0))))
                        }
                        if !tab.isPrivate {
                            ForEach(ExtensionManager.shared.installed.filter { $0.isEnabled && $0.inPageMenu }) { item in
                                Button { finish(.openExtension(item.id)) } label: {
                                    Label { Text(item.name) } icon: { ExtensionIcon(context: item.context) }
                                }
                                .foregroundStyle(.primary)
                            }
                        }
                        if !ExtensionManager.shared.installed.isEmpty, !tab.isPrivate {
                            // A page, not a menu: testers looked for each add-on's switch and settings here.
                            NavigationLink { PageExtensionsView(tab: tab) } label: {
                                Label("Extensions", systemImage: "puzzlepiece.extension")
                            }
                        }
                    }
                    Section("Settings for This Site") {
                        Toggle(isOn: binding(\.blockAds, reload: true)) {
                            Label("Block Ads & Trackers", systemImage: "checkmark.shield")
                        }
                        Toggle(isOn: binding(\.reader)) {
                            Label("Always Use Reader", systemImage: "doc.plaintext")
                        }
                        Toggle(isOn: binding(\.desktop, reload: true)) {
                            Label("Request Desktop Site", systemImage: "desktopcomputer")
                        }
                    }
                    if !tab.isPrivate {
                        Section {
                            Button("Forget This Website", systemImage: "trash", role: .destructive) { confirmForget = true }
                                // The icon follows the accent otherwise; destructive is red throughout.
                                .tint(.red)
                        }
                    }
                }
                // Scrolling took a swipe's first points before the sheet moved, or all of it.
                .scrollDisabled(!scrolls)
                .scrollBounceBehavior(.basedOnSize)
                // Lowered by its header, the sheet would keep a scrolled list that can't be scrolled back.
                // To the bottom, which stops at the list's start; to the top it left out the margin above the row.
                .onChange(of: scrolls) {
                    if !scrolls { withAnimation(.smooth(duration: 0.3)) { list.scrollTo(Self.topRow, anchor: .bottom) } }
                }
                .onScrollGeometryChange(for: CGFloat.self) {
                    $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom
                } action: { _, height in
                    // The bottom inset dips while the sheet resizes; the detent must not follow it mid-drag.
                    guard height > (fit ?? 0) else { return }
                    let wasTop = raised
                    fit = height
                    if wasTop { detent = top }
                }
            }
            // The address with its two actions in one capsule, instead of a title bar with a
            // button in each corner. A bar, so rows under it blur as under every system title.
            .safeAreaBar(edge: .top) { address }
            .background(SwipeBackEnabler())
            // On a list that can't scroll the effect only drew a dark band behind the capsule.
            .scrollEdgeEffectHidden(!scrolls, for: .top)
            .contentMargins(.top, 8, for: .scrollContent)
            .task {
                pageLanguage = await PageTranslator.pageLanguage(tab.webView)
                languageChecked = true
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("Downloads", systemImage: "arrow.down.circle") { finish(.downloads) }
                    Spacer()
                    Button("Settings", systemImage: "gear") { finish(.settings) }
                }
            }
            .confirmationDialog(SiteSettings.site(tab.pageURL).map { String(localized: "Forget \($0)?") }
                                    ?? String(localized: "Forget this website?"),
                                isPresented: $confirmForget, titleVisibility: .visible) {
                Button("Forget", role: .destructive) {
                    Task {
                        await settings.forget(tab.pageURL)
                        tab.webView.reload()
                        dismiss()
                    }
                }
            } message: {
                Text("Its cookies and data on this iPhone are removed, so you're signed out of it.")
            }
        }
        .toggleStyle(AccentSwitch())
        .presentationDetents(centered ? [.large] : [.medium, top], selection: centered ? .constant(.large) : $detent)
        .task { languages = await LanguageAvailability().supportedLanguages }
    }

    private var address: some View {
        HStack(spacing: 4) {
            // The lock and address open the connection's details.
            NavigationLink {
                ConnectionSecurityView(tab: tab)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: tab.pageURL?.scheme == "https" ? "lock.fill" : "lock.open.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    let (host, rest) = Self.shortAddress(tab.pageURL)
                    HStack(spacing: 0) {
                        // The host gives way last, and from its start: its end says whose site it is.
                        Text(host).truncationMode(.head).layoutPriority(1)
                        Text(rest).truncationMode(.tail)
                    }
                    .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .disabled(tab.pageURL == nil)
            // Where Safari keeps them: Reader by the address, sharing beside it.
            if tab.isReaderable {
                Button("Reader", systemImage: "doc.plaintext") { finish(.reader) }
                    .frame(width: 36, height: 40)
            }
            if let url = tab.pageURL {
                Button("Share", systemImage: "square.and.arrow.up") { PageShare.present(url, of: tab) }
                    .accessibilityIdentifier("pageMenuShare")
                    .frame(width: 36, height: 40)
            }
            // In the capsule, not the tiles below: a fifth tile broke its title over two lines. Never for a
            // private tab, which leaves nothing on disk.
            if !tab.isPrivate, let url = tab.pageURL, Bookmarks.isOpenable(url) {
                let saved = Bookmarks.shared.contains(url)
                Button(saved ? "Remove Bookmark" : "Add Bookmark", systemImage: saved ? "bookmark.fill" : "bookmark") {
                    guard !bookmarking else { return }
                    bookmarking = true
                    Task {
                        await Bookmarks.shared.toggle(url, title: tab.title)
                        bookmarking = false
                    }
                }
                .contentTransition(.symbolEffect(.replace))
                // Saved asynchronously, outside any animation, which the replace effect needs.
                .animation(.snappy, value: saved)
                .frame(width: 36, height: 40)
            }
            Button("Copy Link", systemImage: "link") { ActionFeedback.copy(tab.pageURL) }
            .frame(width: 36, height: 40)
            Button("Reload", systemImage: "arrow.clockwise") {
                tab.reload()
                reloads += 1
            }
            .symbolEffect(.rotate, value: reloads)
            .sensoryFeedback(.impact(weight: .light), trigger: reloads)
            .frame(width: 36, height: 40)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .frame(height: 52)
        .background(.fill.tertiary, in: .capsule)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 4)
    }

    /// The address without its scheme, as Safari shows it while editing: up to the host's end, then the rest.
    static func shortAddress(_ url: URL?) -> (host: String, rest: String) {
        guard let url, let scheme = url.scheme else { return ("", "") }
        guard let host = url.host(), !host.isEmpty else { return (url.displayHost, "") }
        let address = String(url.absoluteString.dropFirst(scheme.count + 3))
        guard let end = address.range(of: host, options: .caseInsensitive)?.upperBound else { return (host, "") }
        return (String(address[..<end]), String(address[end...]))
    }

    private var actions: some View {
        HStack(spacing: 10) {
            action("Find", "doc.text.magnifyingglass") { finish(.find) }
            // A Zen folder's tab is already pinned there; unpinning would take it out of the folder.
            if tab.url != nil, !tab.fromZenFolder {
                action(tab.isPinned ? "Unpin" : "Pin", tab.isPinned ? "pin.slash" : "pin") { finish(.pin) }
                // Zen tells them apart: a pin stays in its space, an essential shows in all of them.
                if offersEssentials {
                    action(tab.zenEssentialID == nil ? "Essential" : "Remove",
                           tab.zenEssentialID == nil ? "star" : "star.slash") { finish(.essential) }
                }
            }
            if !tab.isPrivate, !sendTargets.isEmpty {
                Menu {
                    ForEach(sendTargets, id: \.id) { device in
                        Button(NewTabView.shortName(device.displayName)) { finish(.send(device)) }
                    }
                } label: {
                    tile("Send", "laptopcomputer.and.arrow.down")
                }
                .buttonStyle(.bordered)
            }
        }
        // Rounded squares, as Apple's own action tiles, not circles.
        .buttonBorderShape(.roundedRectangle(radius: 16))
        // Neutral, as in the system's own share sheet rows: the coral tint is for state, not every action.
        .tint(.secondary)
        .foregroundStyle(.primary)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func action(_ title: LocalizedStringKey, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) { tile(title, symbol) }.buttonStyle(.bordered)
    }

    private func tile(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title3)
            Text(title).font(.caption)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
    }

    @ViewBuilder private var translation: some View {
        if isTranslated {
            Button("Show Original", systemImage: "character.book.closed") { finish(.showOriginal) }
                .foregroundStyle(.primary)
        } else {
            let target = PageTranslator.target(targetID)
            if let pageLanguage, Self.same(pageLanguage, target) {
                // The page already reads in that language: only another one is on offer.
                Menu { targetPicker } label: { Label("Translate", systemImage: "translate") }
                    .tint(.primary)
            } else {
                HStack {
                    Button("Translate to \(name(target))", systemImage: "translate") { finish(.translate(target)) }
                        .foregroundStyle(.primary)
                        // Until the page's language is known, a tap could translate it into its own.
                        .disabled(!languageChecked)
                    Spacer()
                    Menu { targetPicker } label: { Image(systemName: "chevron.up.chevron.down") }
                }
            }
        }
    }

    /// Same language and script: Simplified and Traditional Chinese share a code but still translate.
    private static func same(_ a: Locale.Language, _ b: Locale.Language) -> Bool {
        let (a, b) = (Locale.Language(identifier: a.maximalIdentifier), Locale.Language(identifier: b.maximalIdentifier))
        return a.languageCode == b.languageCode && a.script == b.script
    }

    private var targetPicker: some View {
        Picker("Translate To", selection: $targetID) {
            Text("iPhone Language").tag("")
            ForEach(languages, id: \.minimalIdentifier) { Text(name($0)).tag($0.minimalIdentifier) }
        }
    }

    private func name(_ language: Locale.Language) -> String {
        Locale.current.localizedString(forIdentifier: language.minimalIdentifier) ?? language.minimalIdentifier
    }

    private func setZoom(_ zoom: Double) {
        // Steps of 0.1 add up to 0.9999…, which read as a changed zoom.
        let zoom = (zoom * 10).rounded() / 10
        settings.update(tab.pageURL, isPrivate: tab.isPrivate) { $0.zoom = zoom }
        // Every open tab of the site, as the setting is the site's; each reads its own private or regular entry.
        let site = SiteSettings.site(tab.pageURL)
        for open in browser.tabs where SiteSettings.site(open.pageURL) == site { open.applyPageZoom(changed: true) }
    }

    /// A toggle for one of the site's settings; those that change how the page loads reload it.
    private func binding(_ key: WritableKeyPath<SiteSettings.Entry, Bool>, reload: Bool = false) -> Binding<Bool> {
        Binding(get: { site[keyPath: key] }, set: { value in
            settings.update(tab.pageURL, isPrivate: tab.isPrivate) { $0[keyPath: key] = value }
            if reload { tab.webView.reload() }
        })
    }

    private func finish(_ action: Action) {
        dismiss()
        onAction(action)
    }
}
