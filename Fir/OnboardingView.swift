import SwiftUI

/// Pages shown once, on the first launch: what Fir is, Zen sync, the gestures nothing on screen explains,
/// Intelligence Search where this iPhone can run it, what new tabs show, how the tab overview looks, and a few
/// settings worth choosing up front.
struct OnboardingView: View {
    let onFinish: () -> Void
    @Environment(AccountService.self) private var account
    @State private var page = 0
    @State private var showSignIn = false
    @AppStorage(SettingsKey.searchEngine) private var engine = SearchEngine.duckDuckGo
    @AppStorage(SettingsKey.searchSuggestions) private var searchSuggestions = true
    @AppStorage(SettingsKey.intelligenceSearch) private var intelligenceSearch = true
    @AppStorage(SettingsKey.whatsNew) private var whatsNew = true
    @AppStorage(SettingsKey.newTabStyle) private var newTabStyle = NewTabStyle.sheet
    @AppStorage(SettingsKey.tabLayout) private var tabLayout = TabLayout.deck
    @AppStorage(SettingsKey.cornerButton) private var cornerButton = CornerButton.tabs
    @State private var blockAds = ContentBlocker.shared.isEnabled
    @State private var pageWidth: CGFloat = 0

    private static let pageCount = IntelligenceSearch.isSupported ? 7 : 6

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < Self.pageCount - 1 {
                    Button("Skip", action: onFinish).foregroundStyle(.secondary)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, 24)

            TabView(selection: $page) {
                welcome.tag(0)
                sync.tag(1)
                gestures.tag(2)
                if IntelligenceSearch.isSupported { intelligence.tag(3) }
                newTabs.tag(Self.pageCount - 3)
                tabOverview.tag(Self.pageCount - 2)
                setup.tag(Self.pageCount - 1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
            .environment(\.onboardingPageWidth, pageWidth)

            PageDots(count: Self.pageCount, current: page)
                .padding(.bottom, 20)
            Button(action: next) {
                Text(page == Self.pageCount - 1 ? "Start Browsing" : "Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.glassProminent)
            .modifier(ProminentLabel())
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .background { OnboardingBackground(page: page) }
        .sheet(isPresented: $showSignIn) { SignInView() }
        .onChange(of: blockAds) { Task { await ContentBlocker.shared.setEnabled(blockAds) } }
        // Signing in from the sync page moves on by itself.
        .onChange(of: account.isSignedIn) { if account.isSignedIn, page == 1 { withAnimation { page = 2 } } }
    }

    private func next() {
        if page < Self.pageCount - 1 {
            withAnimation { page += 1 }
        } else {
            onFinish()
        }
    }

    // MARK: - Pages

    private var welcome: some View {
        OnboardingPage(title: "Welcome to Fir",
                       text: "An open-source iPhone browser. Your Zen or Firefox tabs come along.") {
            GrowingSprig()
                .frame(width: 150, height: 150)
                .background {
                    Circle().fill(Palette.teal.opacity(0.35)).blur(radius: 50).scaleEffect(1.3)
                }
                .padding(.bottom, 12)
        }
    }

    private var sync: some View {
        OnboardingPage(title: "Your tabs, everywhere",
                       text: "Sign in with the Mozilla account from Zen or Firefox. Workspaces, tabs, history and passwords come along.") {
            SyncOrbit()
        } footer: {
            if account.isSignedIn {
                Label(account.email ?? String(localized: "Signed in"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Sign In with Mozilla") { showSignIn = true }
                    .buttonStyle(.glass)
            }
            Text("Fir is an independent app, not affiliated with Zen or Mozilla.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var gestures: some View {
        OnboardingPage(title: "Swipe through tabs",
                       text: "Swipe the bar sideways to switch tabs, or up to see them all.") {
            GestureDemo()
        } footer: {
            Text("Swipe left past the last tab for a new one. Long-press the tabs button for a private tab.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var intelligence: some View {
        OnboardingPage(title: "Intelligence Search",
                       text: "Ask a question and Fir reads the first results for you, then writes one answer with its sources. The answer is written on this iPhone.") {
            IntelligenceSearchDemo()
        } footer: {
            Toggle("Intelligence Search", isOn: $intelligenceSearch)
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Palette.field, in: .capsule)
            if !IntelligenceSearch.isAvailable {
                Text("Turn on Apple Intelligence in iOS Settings to use it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var newTabs: some View {
        OnboardingPage(title: "New tabs",
                       text: "Search right away, or a start page with your pinned and frequent sites and history.") {
            HStack(spacing: 24) {
                ForEach(NewTabStyle.allCases) { style in
                    let selected = newTabStyle == style
                    Button {
                        newTabStyle = style
                    } label: {
                        Choice(name: style.name, selected: selected) { NewTabPreview(style: style, selected: selected) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        } footer: {
            Text("You can change this later in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .sensoryFeedback(.selection, trigger: newTabStyle)
    }

    private var tabOverview: some View {
        OnboardingPage(title: "Your tabs",
                       text: "Cards to swipe through one at a time, or a grid that shows them side by side.") {
            HStack(spacing: 24) {
                ForEach(TabLayout.allCases) { layout in
                    let selected = tabLayout == layout
                    Button {
                        tabLayout = layout
                    } label: {
                        Choice(name: layout.name, selected: selected) { TabLayoutPreview(layout: layout, selected: selected) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        } footer: {
            Text("You can change this later in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .sensoryFeedback(.selection, trigger: tabLayout)
    }

    /// The same settings as in Settings. Not a Form: inside the paged TabView its margins came out
    /// lopsided on a phone, flush with the left edge.
    private var setup: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Make it yours").font(.brandHeading(.largeTitle))
                Text("You can change these later in Settings.")
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                SettingsGroup("Search", footer: "Suggestions send what you type to the search engine.") {
                    HStack {
                        Text("Search Engine")
                        Spacer()
                        Picker("Search Engine", selection: $engine) {
                            // Custom only once chosen in Settings, where its address is typed; onboarding can be shown again.
                            ForEach(engine == .custom ? SearchEngine.allCases : SearchEngine.presets) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .tint(.secondary)
                    }
                    Divider()
                    Toggle("Search Suggestions", isOn: $searchSuggestions)
                }
                SettingsGroup("Tabs", footer: "New Tab puts + in its place. Swipe up on the address bar for your tabs, or touch and hold + for the tab menu.") {
                    HStack {
                        Text("Tabs Button")
                        Spacer()
                        Picker("Tabs Button", selection: $cornerButton) {
                            ForEach(CornerButton.allCases) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .tint(.secondary)
                    }
                }
                SettingsGroup("Privacy", footer: "Private tabs leave nothing behind. You can also lock Fir with Face ID in Settings.") {
                    Toggle("Block Ads & Trackers", isOn: $blockAds)
                }
                SettingsGroup(nil, footer: "A short list of changes after a major update.") {
                    Toggle("What's New After Updates", isOn: $whatsNew)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 40)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

}

/// A grouped section as in Settings: a header, rows on a rounded card, and a footer.
private struct SettingsGroup<Rows: View>: View {
    let header: LocalizedStringKey?
    let footer: LocalizedStringKey
    @ViewBuilder let rows: Rows

    init(_ header: LocalizedStringKey?, footer: LocalizedStringKey, @ViewBuilder rows: () -> Rows) {
        self.header = header
        self.footer = footer
        self.rows = rows()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let header {
                Text(header).font(.headline).foregroundStyle(.secondary).padding(.horizontal, 16)
            }
            VStack(spacing: 12) { rows }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 26, style: .continuous))
            Text(footer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 8)
    }
}

/// An icon in a glass circle beside a title and a line of detail.
struct FeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    init(_ symbol: String, _ title: String, _ detail: String) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
    }

    var body: some View {
        // The icon sits by the title, not halfway down a detail that wraps to several lines.
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Palette.teal)
                .frame(width: 48, height: 48)
                .glassEffect(.regular, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary)
            }
        }
    }
}

/// The onboarding sketches' springs, shared so a sketch and its border move as one.
private enum ChoiceMotion {
    static let sketch = Animation.spring(duration: 0.45, bounce: 0.35)
    /// Livelier, each tile a beat after the last.
    static let tiles = Animation.spring(duration: 0.4, bounce: 0.45)
}

/// A sketch to pick, with its name and tick. Each change animates where it is made: animations set around the
/// sketch (withAnimation, or on the whole choice) left it jumping.
private struct Choice<Preview: View>: View {
    let name: String
    let selected: Bool
    @ViewBuilder let preview: Preview

    var body: some View {
        VStack(spacing: 12) {
            preview
                .frame(width: 120, height: 240)
                .scaleEffect(selected ? 1 : 0.92)
                .opacity(selected ? 1 : 0.7)
                .animation(ChoiceMotion.sketch, value: selected)
            Text(name).font(.subheadline.weight(.medium))
            ChoiceMark(selected: selected)
        }
    }
}

/// The tick under a choice. Quick, with its colour changing alongside: a slow swap kept a grey ticked circle on the
/// choice just left.
private struct ChoiceMark: View {
    let selected: Bool

    var body: some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.title2)
            .foregroundStyle(selected ? Palette.teal : .secondary)
            .contentTransition(.symbolEffect(.replace, options: .speed(2)))
            .animation(.snappy(duration: 0.2), value: selected)
    }
}

/// A phone sketch of each style: the search sheet over a page, or the start page above its bar.
private struct NewTabPreview: View {
    let style: NewTabStyle
    let selected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        ZStack(alignment: .bottom) {
            if style == .sheet {
                Color(.systemGray5)
                VStack(alignment: .leading, spacing: 10) {
                    Capsule().fill(Color(.systemGray5)).frame(height: 18)
                    ForEach(0..<3, id: \.self) { _ in row }
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: 110, alignment: .top)
                .background(Color(.systemBackground),
                            in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous))
                // Chosen, the sheet rises as it does over a page.
                .offset(y: selected ? 0 : 60)
                .animation(ChoiceMotion.sketch, value: selected)
            } else {
                Color(.systemBackground)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        ForEach(0..<4, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Palette.teal.opacity(selected ? 0.6 : 0.3))
                                .aspectRatio(1, contentMode: .fit)
                                .scaleEffect(selected ? 1 : 0.6)
                                .animation(ChoiceMotion.tiles.delay(Double(index) * 0.04), value: selected)
                        }
                    }
                    ForEach(0..<4, id: \.self) { _ in row }
                    Spacer(minLength: 0)
                    Capsule().fill(Color(.systemGray5)).frame(height: 18)
                }
                .padding(12)
                .padding(.top, 16)
            }
        }
        .clipShape(shape)
        .overlay(shape.stroke(selected ? Palette.teal : Color(.separator), lineWidth: selected ? 3 : 1))
        .animation(ChoiceMotion.sketch, value: selected)
    }

    private var row: some View {
        HStack(spacing: 6) {
            Circle().fill(Color(.systemGray4)).frame(width: 12, height: 12)
            Capsule().fill(Color(.systemGray4)).frame(height: 6)
        }
    }
}

/// A phone sketch of each tab overview: overlapping cards that fan out when chosen, or a grid of tiles.
private struct TabLayoutPreview: View {
    let layout: TabLayout
    let selected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        ZStack {
            Color(.systemGray5)
            if layout == .deck {
                ForEach(0..<3, id: \.self) { index in
                    let rel = CGFloat(index - 1)
                    card(radius: 10)
                        .frame(width: 56, height: 116)
                        // Chosen, the cards fan out as the deck lays them.
                        .offset(x: rel * (selected ? 28 : 10))
                        .animation(ChoiceMotion.sketch, value: selected)
                        .zIndex(Double(index))
                }
            } else {
                // Plain stacks: in a LazyVGrid the sketch's border and fade jumped when it was left, while the
                // tiles animated.
                VStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(0..<2, id: \.self) { column in
                                card(radius: 7)
                                    .frame(height: 58)
                                    .scaleEffect(selected ? 1 : 0.7)
                                    .animation(ChoiceMotion.tiles.delay(Double(row * 2 + column) * 0.04),
                                               value: selected)
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
        .clipShape(shape)
        .overlay(shape.stroke(selected ? Palette.teal : Color(.separator), lineWidth: selected ? 3 : 1))
        .animation(ChoiceMotion.sketch, value: selected)
    }

    private func card(radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color(.systemBackground))
            .overlay(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(Palette.teal.opacity(selected ? 0.6 : 0.3)).frame(height: 5)
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(Color(.systemGray4)).frame(height: 4)
                    }
                }
                .padding(7)
            }
            // Overlapping, same-coloured cards need their edges drawn to read as separate cards.
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color(.systemGray3), lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
    }
}

/// A made-up search playing on a loop: pages read one by one, then the answer. Nothing is loaded.
private struct IntelligenceSearchDemo: View {
    private static let sites = ["cooking.example", "kitchen.example", "recipes.example"]
    /// How many sites are showing; past their count, the answer takes over.
    @State private var stage = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("how to poach an egg", systemImage: "sparkles")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            if stage <= Self.sites.count {
                ForEach(Array(Self.sites.prefix(stage).enumerated()), id: \.offset) { index, site in
                    HStack(spacing: 10) {
                        SiteIcon(host: site, size: 24, fetch: false)
                        Text(verbatim: site).font(.subheadline).lineLimit(1)
                        Spacer(minLength: 0)
                        if index < stage - 1 {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.teal)
                        } else {
                            ProgressView()
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Simmer it for about three minutes").font(.headline)
                    Text("🍳 Add a splash of vinegar [1]").font(.subheadline)
                    Text("🥄 Slide it in from a small bowl [2]").font(.subheadline)
                    Text("⏱ Lift it out with a slotted spoon [3]").font(.subheadline)
                }
                .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Fixed, so the page's text doesn't move as the demo plays.
        .frame(height: 170)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .background {
            Ellipse()
                .fill(LinearGradient(colors: [Palette.teal, Color(light: 0x7A62C9, dark: 0x9A84E6)],
                                     startPoint: .leading, endPoint: .trailing))
                .blur(radius: 44)
                .opacity(0.45)
        }
        .task(id: reduceMotion) {
            guard !reduceMotion else { return stage = Self.sites.count + 1 }
            while !Task.isCancelled {
                for next in 0...(Self.sites.count + 1) {
                    withAnimation(.smooth) { stage = next }
                    let pause: Duration = next > Self.sites.count ? .seconds(3.5) : .seconds(1)
                    try? await Task.sleep(for: pause)
                    guard !Task.isCancelled else { return }
                }
            }
        }
    }
}

private struct OnboardingPage<Art: View, Footer: View>: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey?
    @ViewBuilder let art: Art
    @ViewBuilder var footer: Footer

    var body: some View {
        // Scrolls only when too tall, as on a phone on its side or with large text: a ScrollView clips the art's glow.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content.frame(maxWidth: .infinity) }
        }
    }

    private var content: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 0)
            art.modifier(Parallax())
            VStack(spacing: 12) {
                Text(title).font(.brandHeading(.largeTitle)).multilineTextAlignment(.center)
                if let text {
                    Text(text)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            footer
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 32)
    }
}

extension OnboardingPage where Footer == EmptyView {
    init(title: LocalizedStringKey, text: LocalizedStringKey?, @ViewBuilder art: () -> Art) {
        self.init(title: title, text: text, art: art, footer: { EmptyView() })
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Color.primary : Color.secondary.opacity(0.4))
                    .frame(width: index == current ? 20 : 8, height: 8)
            }
        }
        .animation(.snappy, value: current)
    }
}
