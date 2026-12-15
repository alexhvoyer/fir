import SwiftUI
import WebKit

/// A glance or a link from another app, live over the current page. It becomes a tab only when asked, so
/// links glanced at don't pile up in the deck.
struct LinkSheet: View {
    let page: BrowserModel.SheetPage
    let depth: Int
    @Environment(BrowserModel.self) private var browser
    @Environment(AccountService.self) private var account
    @State private var detent: PresentationDetent = Self.resting

    private static let resting = PresentationDetent.fraction(0.8)

    var body: some View {
        PageHost(webView: page.tab.webView)
            .ignoresSafeArea(edges: .bottom)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .presentationDetents([Self.resting, .large], selection: $detent)
            // A scroll moves the page; only the header drags the sheet.
            .presentationContentInteraction(.scrolls)
            .onChange(of: detent) { if detent == .large { open() } }
            .sheet(item: browser.sheetPage(at: depth + 1)) { LinkSheet(page: $0, depth: depth + 1) }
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
                Text(page.tab.pageURL?.host() ?? "")
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(.fill.tertiary, in: .capsule)
            // The bar's progress line: until the first paint the sheet below is blank.
            .overlay(alignment: .bottom) { LoadingLine(tab: page.tab) }
            if !page.tab.isPrivate, !targets.isEmpty { targetMenu }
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
    }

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

    /// At once, without the sheet sliding away: the page it showed is already the tab in front.
    private func open() {
        // The tab's host gives the page a top inset the sheet didn't: the reading position is kept from the top.
        let scroll = page.tab.webView.scrollView
        let fromTop = scroll.contentOffset.y + scroll.adjustedContentInset.top
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { browser.openSheetPage() }
        DispatchQueue.main.async { scroll.contentOffset.y = fromTop - scroll.adjustedContentInset.top }
    }

    /// The sheet tab's web view. A tab made of it takes it into its own host, so this one lets go only of its own.
    private struct PageHost: UIViewRepresentable {
        let webView: WKWebView

        func makeUIView(context: Context) -> UIView {
            let container = UIView()
            container.backgroundColor = .systemBackground
            return container
        }

        func updateUIView(_ container: UIView, context: Context) {
            guard webView.superview == nil || webView.superview === container || webView.window == nil else { return }
            if webView.superview !== container {
                webView.frame = container.bounds
                webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                webView.isHidden = false
                container.addSubview(webView)
            }
        }

        static func dismantleUIView(_ container: UIView, coordinator: ()) {
            for case let webView as WKWebView in container.subviews { webView.removeFromSuperview() }
        }
    }
}

extension BrowserModel {
    /// The sheet page at a depth of the stack; closing one closes those above it.
    func sheetPage(at depth: Int) -> Binding<SheetPage?> {
        Binding(get: { self.sheetPages.indices.contains(depth) ? self.sheetPages[depth] : nil },
                set: { if $0 == nil { self.closeSheetPages(from: depth) } })
    }
}
