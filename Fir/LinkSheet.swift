import CoreImage
import Photos
import SwiftUI
import WebKit

/// A glance or a link from another app, live over the current page. It becomes a tab only when asked, so
/// links glanced at don't pile up in the deck.
struct LinkSheet: View {
    let page: BrowserModel.SheetPage
    let depth: Int
    @Environment(BrowserModel.self) private var browser
    @Environment(AccountService.self) private var account
    @State private var detent: PresentationDetent
    /// Still at the hold's peek: swapped in at another height, the sheet jumped there with no motion.
    @State private var rising: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    /// Opening as a tab: the header folds away and the live page takes the whole sheet first.
    @State private var expanding = false
    /// The colour along the page's top edge, for the header: theme-color and the page background often differ from it.
    @State private var topColor: UIColor?

    private static let resting = PresentationDetent.fraction(0.8)
    private static let peek = PresentationDetent.height(LinkPeekSheet.peek)

    init(page: BrowserModel.SheetPage, depth: Int) {
        self.page = page
        self.depth = depth
        _detent = State(initialValue: page.fromPeek ? Self.peek : Self.resting)
        _rising = State(initialValue: page.fromPeek)
    }

    var body: some View {
        // Hidden until the first commit: before it WebKit shows a blank white page, cut sharp under the header.
        PageHost(webView: page.tab.webView, shown: page.tab.pageURL != nil, onScrollSettled: sampleTop)
            .ignoresSafeArea(edges: .bottom)
            .overlay {
                if page.tab.pageURL == nil && page.tab.isLoading { ProgressView().controlSize(.large) }
            }
            // The header's colour runs a little over the page's top. Not a mask: masking the live page
            // dropped frames while the sheet moved.
            .overlay(alignment: .top) {
                if let headerFill, !expanding {
                    let color = Color(uiColor: headerFill)
                    LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 16)
                        .allowsHitTesting(false)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            // On the keyboard, as over a tab's page.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PasswordFillBar(autofill: .shared, webView: page.tab.webView)
                    .animation(.snappy, value: PasswordAutofill.shared.offer?.host)
            }
            .modifier(SavePasswordAlert(inFront: browser.sheetPages.last?.tab === page.tab))
            .presentationDetents(rising ? [Self.peek, Self.resting] : [Self.resting, .large], selection: $detent)
            // No dimming at the peek, as before the page came in: the dimming then grows with the sheet instead of snapping on.
            .presentationBackgroundInteraction(rising ? .enabled(upThrough: Self.peek) : .automatic)
            .task {
                guard rising else { return }
                withAnimation(.smooth(duration: 0.4)) { detent = Self.resting } completion: { rising = false }
            }
            // A scroll moves the page; only the header drags the sheet.
            .presentationContentInteraction(.scrolls)
            // Pulled to the top the page already fills the sheet: it becomes the tab at once, with no fold to wait for.
            .onChange(of: detent) { if detent == .large, !expanding { becomeTab() } }
            .sheet(item: browser.sheetPage(at: depth + 1)) { LinkSheet(page: $0, depth: depth + 1) }
            .task(id: TopSample(url: page.tab.pageURL, loading: page.tab.isLoading, painted: page.tab.hasPainted)) {
                guard page.tab.pageURL != nil else { return topColor = nil }
                // Again a moment later: the first paint comes after the commit, late styles after it.
                for delay in [0.1, 0.5] {
                    try? await Task.sleep(for: .seconds(delay))
                    guard !Task.isCancelled else { return }
                    sampleTop()
                }
            }
    }

    private struct TopSample: Equatable {
        let url: URL?
        let loading: Bool
        let painted: Bool
    }

    private func sampleTop() {
        let webView = page.tab.webView
        guard webView.window != nil, page.tab.pageURL != nil, webView.bounds.width > 0 else { return }
        let config = WKSnapshotConfiguration()
        // A little below the edge: a page's top border or shadow line tinted the whole header.
        config.rect = CGRect(x: 0, y: 4, width: webView.bounds.width, height: 6)
        config.snapshotWidth = 32
        config.afterScreenUpdates = false
        webView.takeSnapshot(with: config) { image, _ in
            guard let image, let color = Self.average(image) else { return }
            withAnimation(.easeOut(duration: 0.25)) { topColor = color }
        }
    }

    private static let colorContext = CIContext(options: [.workingColorSpace: NSNull()])

    private static func average(_ image: UIImage) -> UIColor? {
        guard let input = CIImage(image: image) else { return nil }
        let mean = input.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: input.extent)])
        var pixel = [UInt8](repeating: 0, count: 4)
        colorContext.render(mean, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                            format: .RGBA8, colorSpace: nil)
        return UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
    }

    private var headerFill: UIColor? { page.tab.pageURL == nil ? nil : topColor ?? page.tab.toolbarColor }

    private var headerScheme: ColorScheme {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard let headerFill, headerFill.getRed(&r, green: &g, blue: &b, alpha: &a) else { return colorScheme }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5 ? .dark : .light
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                // Before the first commit there is no page yet, so an open lock would read as insecure.
                if let url = page.tab.pageURL {
                    Image(systemName: url.scheme == "https" ? "lock.fill" : "lock.open.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                // The committed address only, as the address bar shows it.
                Text(page.tab.pageURL?.displayHost ?? "")
                    .lineLimit(1)
                    // Its end says whose site it is.
                    .truncationMode(.head)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(.fill.tertiary, in: .capsule)
            // The bar's progress line: until the first paint the sheet below is blank.
            .overlay(alignment: .bottom) { LoadingLine(tab: page.tab) }
            if showsTargets { targetMenu }
            actionsMenu
            Button("Open as Tab", systemImage: "arrow.up.right", action: open)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.fill.tertiary, in: .circle)
                .accessibilityIdentifier("linkSheetOpen")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 10)
        .frame(height: expanding ? 0 : nil, alignment: .top)
        .clipped()
        .opacity(expanding ? 0 : 1)
        // In the page's own colour, as the iPad's bar: glass over a coloured page read as a band apart from it.
        .background {
            if let headerFill { Color(uiColor: headerFill).ignoresSafeArea() }
        }
        .environment(\.colorScheme, headerScheme)
        .animation(.easeOut(duration: 0.25), value: headerFill)
    }

    /// Only Zen gives a choice worth a button; without it the arrow's own new tab is the one target.
    private var showsTargets: Bool {
        !page.tab.isPrivate && account.zenWorkspaces?.spaces.isEmpty == false && !targets.isEmpty
    }

    /// A long press opens the sheet with no menu, so the link actions live here; This Tab too without a workspace button.
    private var actionsMenu: some View {
        Menu {
            if !showsTargets, page.source != nil {
                Button("Open in This Tab", systemImage: "square.on.square") {
                    browser.setTarget(.thisTab, at: depth)
                    open()
                }
            }
            if let url {
                Button("Open in New Tab", systemImage: "plus.square.on.square") {
                    browser.openInBackground(url, in: page.home.space)
                }
                if !page.tab.isPrivate {
                    Button("Open in Private Tab", systemImage: "eyes") {
                        browser.openInBackground(url, in: BrowserModel.privateSpace)
                    }
                }
                Button("Copy Link", systemImage: "doc.on.doc") { ActionFeedback.copy(url) }
                Button("Share", systemImage: "square.and.arrow.up") { PageShare.present(url, of: page.tab) }
            }
            if let image = page.tab.linkImage {
                Button("Save Image", systemImage: "square.and.arrow.down") { save(image) }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.fill.tertiary, in: .circle)
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("linkSheetMore")
    }

    private func save(_ image: LinkImage) {
        let store = page.tab.webView.configuration.websiteDataStore
        Task {
            if await ImageSaver.save(image.url, store: store, referer: image.page) {
                ActionFeedback.show(.imageSaved)
            } else {
                ActionFeedback.failed()
            }
        }
    }

    /// The page the sheet shows, or the pressed link until it commits.
    private var url: URL? { page.tab.pageURL ?? page.tab.url }

    /// Where Open puts the page: This Tab for a glance, then each Zen workspace, or a new tab outside them.
    private var targets: [BrowserModel.SheetTarget] {
        let spaces = account.zenWorkspaces?.spaces.map { BrowserModel.SheetTarget.space($0.id) } ?? []
        let home = spaces.contains(page.home) ? [] : [page.home]
        let all = (page.source == nil ? [] : [BrowserModel.SheetTarget.thisTab]) + home + spaces
        // Alone, the starting target is no choice.
        return all == [page.home] ? [] : all
    }

    private var targetMenu: some View {
        Menu {
            Picker("Open in", selection: Binding(get: { page.target }, set: { browser.setTarget($0, at: depth) })) {
                ForEach(targets, id: \.self) { target in
                    Text(name(of: target)).tag(target)
                }
            }
            .pickerStyle(.inline)
        } label: {
            glyph
                .frame(width: 44, height: 44)
                .background(.fill.tertiary, in: .circle)
        }
        .accessibilityLabel("Open in")
        .accessibilityValue(name(of: page.target))
        .accessibilityIdentifier("linkSheetTarget")
    }

    /// The target's emoji, or its first letter without one.
    @ViewBuilder private var glyph: some View {
        switch page.target {
        case .thisTab:
            Image(systemName: "square.on.square")
        case .space(let id):
            if let space = space(id) {
                if let icon = space.icon, !icon.isEmpty { Text(icon) } else { Text(space.name.prefix(1).uppercased()).font(.headline) }
            } else {
                // This iPhone's own tabs, outside any Zen workspace.
                Image(systemName: "plus.square.on.square")
            }
        }
    }

    private func name(of target: BrowserModel.SheetTarget) -> String {
        switch target {
        case .thisTab: String(localized: "This Tab")
        case .space(let id): space(id).map { [$0.icon, $0.name].compactMap { $0 }.joined(separator: " ") } ?? String(localized: "New Tab")
        }
    }

    private func space(_ id: String?) -> ZenWorkspaces.Space? {
        account.zenWorkspaces?.spaces.first { $0.id == id }
    }

    /// As Apple's sheets expand: the sheet goes to the top, the header folds away, and the page that fills it becomes the tab.
    private func open() {
        guard !expanding else { return }
        guard page.target != .thisTab, !reduceMotion else { return becomeTab() }
        withAnimation(.smooth(duration: 0.3)) {
            expanding = true
            detent = .large
        } completion: {
            // A link from another app may have replaced this page, or the sheet gone, while it folded.
            guard browser.sheetPages.last?.tab === page.tab else { return }
            becomeTab()
        }
    }

    /// At once, without the sheet sliding away: the page it showed is already the tab in front.
    private func becomeTab() {
        let webView = page.tab.webView
        // The tab's host gives the page a top inset the sheet didn't: the reading position is kept from the top.
        let scroll = webView.scrollView
        let fromTop = scroll.contentOffset.y + scroll.adjustedContentInset.top
        // Taken before the page leaves the sheet, or it shows black, then the blurred tab behind.
        let unfold = page.target == .thisTab ? nil : SheetUnfold(over: webView)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { browser.openSheetPage() }
        DispatchQueue.main.async {
            scroll.contentOffset.y = fromTop - scroll.adjustedContentInset.top
            unfold?.run(onto: webView, moving: !reduceMotion)
        }
    }

    /// The sheet's picture over the tab it became: once the sheet is gone it rises onto the live page,
    /// which sits there already, and fades.
    @MainActor private struct SheetUnfold {
        let shot: UIView
        let page: CGRect
        weak var sheet: UIViewController?

        init?(over webView: WKWebView) {
            guard let window = webView.window, let shot = window.snapshotView(afterScreenUpdates: false) else { return nil }
            shot.frame = window.bounds
            shot.isUserInteractionEnabled = false
            window.addSubview(shot)
            self.shot = shot
            page = Self.page(of: webView, in: window)
            var responder: UIResponder? = webView
            while let next = responder?.next, !(next is UIViewController) { responder = next }
            sheet = responder?.next as? UIViewController
        }

        func run(onto webView: WKWebView, moving: Bool) {
            guard let window = shot.window else { return }
            // On iPad the sheet floats in the middle, so it only fades. On iPhone the sheet's page grows onto
            // the tab's page, which a side column may narrow.
            var unfolded = CGAffineTransform.identity
            if moving, UIDevice.current.userInterfaceIdiom == .phone, webView.window === window, page.width > 0 {
                let target = Self.page(of: webView, in: window)
                let scale = target.width / page.width
                let mid = CGPoint(x: window.bounds.midX, y: window.bounds.midY)
                unfolded = CGAffineTransform(translationX: target.minX - mid.x - scale * (page.minX - mid.x),
                                             y: target.minY - mid.y - scale * (page.minY - mid.y))
                    .scaledBy(x: scale, y: scale)
            }
            // Moving at once: waiting for the sheet first left the full page frozen for a moment.
            UIView.animate(springDuration: 0.28, bounce: 0) { shot.transform = unfolded }
            let start = ContinuousClock.now
            Task {
                // The sheet can stay a few frames after its dismissal; the picture must outlast it.
                for _ in 0..<30 where sheet?.presentingViewController != nil { try? await Task.sleep(for: .milliseconds(16)) }
                // Opaque until nearly in place: faded sooner, the live page showed through twice; after the
                // spring settles, the header lingered under the status bar.
                let waited = (ContinuousClock.now - start) / .seconds(1)
                UIView.animate(withDuration: 0.12, delay: moving ? max(0, 0.22 - waited) : 0) { shot.alpha = 0 } completion: { _ in
                    shot.removeFromSuperview()
                }
            }
        }

        /// The page's visible area below its top inset, in window points.
        private static func page(of webView: WKWebView, in window: UIWindow) -> CGRect {
            let inset = webView.scrollView.adjustedContentInset.top
            return webView.convert(CGRect(x: 0, y: inset, width: webView.bounds.width, height: webView.bounds.height - inset), to: window)
        }
    }

    /// The sheet tab's web view. A tab made of it takes it into its own host, so this one lets go only of its own.
    private struct PageHost: UIViewRepresentable {
        let webView: WKWebView
        let shown: Bool
        /// After a scroll comes to rest: the page's top edge, which the header matches, may have changed.
        let onScrollSettled: () -> Void

        final class Coordinator {
            var watch: NSKeyValueObservation?
            var settle: DispatchWorkItem?
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeUIView(context: Context) -> UIView {
            let container = UIView()
            container.backgroundColor = .systemBackground
            container.alpha = shown ? 1 : 0
            return container
        }

        func updateUIView(_ container: UIView, context: Context) {
            let coordinator = context.coordinator
            let settled = onScrollSettled
            if coordinator.watch == nil {
                coordinator.watch = webView.scrollView.observe(\.contentOffset) { _, _ in
                    MainActor.assumeIsolated {
                        coordinator.settle?.cancel()
                        let work = DispatchWorkItem(block: settled)
                        coordinator.settle = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
                    }
                }
            }
            if container.alpha != (shown ? 1 : 0) {
                UIView.animate(withDuration: 0.25) { container.alpha = shown ? 1 : 0 }
            }
            guard webView.superview == nil || webView.superview === container || webView.window == nil else { return }
            if webView.superview !== container {
                webView.frame = container.bounds
                webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                webView.isHidden = false
                container.addSubview(webView)
            }
        }

        static func dismantleUIView(_ container: UIView, coordinator: Coordinator) {
            coordinator.watch = nil
            coordinator.settle?.cancel()
            for case let webView as WKWebView in container.subviews { webView.removeFromSuperview() }
        }
    }
}

/// The link sheet while a link is held: the same sheet, at a peek, that the glance then grows.
struct LinkPeekSheet: View {
    /// Over the whole bar, and high enough to read as the sheet coming (owner's call).
    static let peek: CGFloat = 200

    var body: some View {
        Color.clear
            .presentationDetents([.height(Self.peek)])
            .presentationDragIndicator(.visible)
            // The finger is still on the page: no dimming. Still swipeable, so a hold whose end got lost leaves no stuck sheet.
            .presentationBackgroundInteraction(.enabled)
    }
}

extension BrowserModel {
    /// The first link sheet: up for a held link's peek and for any sheet page.
    var linkSheetShown: Binding<Bool> {
        Binding(get: { !self.sheetPages.isEmpty || self.linkPeek != .none },
                set: { if !$0 { self.linkPeek = .none; self.closeSheetPages() } })
    }

    /// The sheet page at a depth of the stack; closing one closes those above it.
    func sheetPage(at depth: Int) -> Binding<SheetPage?> {
        Binding(get: { self.sheetPages.indices.contains(depth) ? self.sheetPages[depth] : nil },
                set: { if $0 == nil { self.closeSheetPages(from: depth) } })
    }
}

/// Saves a page's image to Photos. Fetched with no disk cache, so a private page's image leaves no copy outside Photos.
enum ImageSaver {
    private static let limit = 50 << 20
    /// The page chose the address: only web and inline images, never files or app schemes.
    static let schemes: Set = ["https", "data"]

    static func save(_ url: URL, store: WKWebsiteDataStore, referer: URL?) async -> Bool {
        guard let data = await fetch(url, store: store, referer: referer), UIImage(data: data) != nil else { return false }
        let access = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard access == .authorized || access == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
    }

    private static func fetch(_ url: URL, store: WKWebsiteDataStore, referer: URL?) async -> Data? {
        guard schemes.contains(url.scheme?.lowercased() ?? "") else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 30
        var request = URLRequest(url: url)
        if let host = url.host(), let referer, let page = referer.host(), url.scheme == "https" {
            // As WebKit would: the page's own site gets its cookies, other hosts none, and the Referer is the origin only.
            if sameSite(host, page) {
                for cookie in await store.httpCookieStore.allCookies() where sameSite(host, cookie.domain) {
                    config.httpCookieStorage?.setCookie(cookie)
                }
            }
            let port = referer.port.map { ":\($0)" } ?? ""
            request.setValue("\(referer.scheme ?? "https")://\(page)\(port)/", forHTTPHeaderField: "Referer")
        }
        let receiver = LimitedDownload(limit: limit)
        let session = URLSession(configuration: config, delegate: receiver, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let answer = try? await withCheckedThrowingContinuation { continuation in
            receiver.continuation = continuation
            session.dataTask(with: request).resume()
        }
        guard let (data, response) = answer else { return nil }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
        return data
    }

    /// One host equals or lies under the other, as a cookie domain matches.
    private static func sameSite(_ host: String, _ other: String) -> Bool {
        let a = host.lowercased(), b = other.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return a == b || a.hasSuffix("." + b) || b.hasSuffix("." + a)
    }
}
