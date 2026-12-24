import SwiftUI

/// The long-press menu of a card's picture, in the deck and the grid.
///
/// UIKit's own interaction, not `contextMenu`: the system fades the card it lifts, so the deck showed through it,
/// and leaves a copy behind. Here it lifts an empty view, and one opaque card moves with it.
struct CardContextMenu: ViewModifier {
    @Environment(AccountService.self) private var account
    /// The card without its shadow, as the menu lifts it.
    let card: CardImage
    /// No menu without it.
    let menu: TabMenu?
    let space: ZenWorkspaces.Space?
    let local: Bool
    @State private var lifted = false

    func body(content: Content) -> some View {
        content
            .accessibilityActions {
                // Always: nothing tells when Voice Control or Full Keyboard Access is on.
                if let menu {
                    // By position: two folders can share a name.
                    ForEach(Array(Self.named(elements(menu) { $0() }).enumerated()), id: \.offset) { _, item in
                        Button(item.name) { item.action.performWithSender(nil, target: nil) }
                    }
                }
            }
            .opacity(lifted ? 0 : 1)
            .overlay {
                if let menu {
                    CardMenuHost(card: card, lifted: $lifted) { run in elements(menu, run: run) }
                        .accessibilityHidden(true)
                }
            }
    }

    private func elements(_ menu: TabMenu, run: @escaping (@escaping () -> Void) -> Void) -> [UIMenuElement] {
        let tab = card.tab
        return menu.elements(for: tab, space: space, local: local, account: account) { action in
            // The card may have been closed by sync while its menu was open.
            run { if menu.editor.browser.tabs.contains(where: { $0.id == tab.id }) { action() } }
        }
    }

    /// The menu laid out flat for assistive technologies, a submenu's items under its title.
    private static func named(_ elements: [UIMenuElement], under title: String = "") -> [(name: String, action: UIAction)] {
        elements.flatMap { element -> [(name: String, action: UIAction)] in
            if let menu = element as? UIMenu { return named(menu.children, under: menu.title) }
            guard let action = element as? UIAction else { return [] }
            return [(title.isEmpty ? action.title : "\(title): \(action.title)", action)]
        }
    }
}

extension TabMenu {
    /// What can be done with a tab: pins, folders, unloading and closing. `run` holds an action until the card is back.
    func elements(for tab: BrowserTab, space: ZenWorkspaces.Space?, local: Bool, account: AccountService,
                  run: @escaping (@escaping () -> Void) -> Void) -> [UIMenuElement] {
        func item(_ title: String, _ image: String, destructive: Bool = false, _ action: @escaping () -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: image), attributes: destructive ? .destructive : []) { _ in run(action) }
        }
        let pinnable = tab.url != nil && !tab.fromZenFolder && !tab.isTile(in: account.zenWorkspaces)

        var row: [UIMenuElement] = []
        if pinnable {
            row.append(item(tab.isPinned ? String(localized: "Unpin") : String(localized: "Pin"),
                            tab.isPinned ? "pin.slash" : "pin") { editor.togglePin(tab) })
        }
        if !tab.isPrivate, let url = tab.url, Bookmarks.isOpenable(url) {
            let saved = Bookmarks.shared.contains(url)
            row.append(item(saved ? String(localized: "Unsave") : String(localized: "Save"),
                            saved ? "bookmark.slash" : "bookmark") {
                Task { await Bookmarks.shared.toggle(url, title: tab.title) }
            })
        }
        // Not private: a bare share sheet would hand the address to Fir's own extension and outlive the lock.
        if !tab.isPrivate, let url = tab.url, ["http", "https"].contains(url.scheme?.lowercased()) {
            row.append(item(String(localized: "Share"), "square.and.arrow.up") { PageShare.present(link: url) })
        }

        var places: [UIMenuElement] = []
        if pinnable, editor.offersEssentials(tab) {
            let added = tab.zenEssentialID != nil
            places.append(item(added ? String(localized: "Remove from Essentials") : String(localized: "Add to Essentials"),
                               added ? "star.slash" : "star") { editor.toggleEssential(tab) })
        }
        func addToFolder(_ folders: [UIMenuElement]) -> UIMenu {
            let new = item(String(localized: "New Folder…"), "plus") { newFolder(tab) }
            return UIMenu(title: String(localized: "Add to Folder"), image: UIImage(systemName: "folder.badge.plus"),
                          children: folders + [new])
        }
        if let space {
            if tab.fromZenFolder {
                places.append(item(String(localized: "Remove from Folder"), "folder.badge.minus", destructive: true) {
                    editor.removeFromFolder(tab)
                })
            } else if tab.url != nil {
                places.append(addToFolder(space.folders.map { folder in
                    item(folder.name, "folder") { editor.addToFolder(tab, folder: folder.id, in: space) }
                }))
            }
        } else if local {
            if tab.localFolderID != nil {
                places.append(item(String(localized: "Remove from Folder"), "folder.badge.minus") {
                    editor.browser.removeFromLocalFolder(tab)
                })
            } else {
                places.append(addToFolder(editor.browser.localFolders.map { folder in
                    item(folder.name, "folder") { editor.browser.addToLocalFolder(tab, folder.id) }
                }))
            }
        }

        var leave: [UIMenuElement] = []
        if tab.fromZenFolder, tab.wasOpened {
            leave.append(item(String(localized: "Unload Tab"), "moon.zzz") { close(tab) })
        }
        // Out of Zen's folder too: the swipe only unloads, this is the way to get rid of it.
        leave.append(item(String(localized: "Close Tab"), "xmark", destructive: true) {
            if tab.fromZenFolder { editor.closeAndRemoveFromFolder(tab) } else { close(tab) }
        })

        // A row of icons, as Safari puts the actions used most at the top of a tab's menu.
        let icons = UIMenu(options: .displayInline, children: row)
        icons.preferredElementSize = .medium
        return [icons, UIMenu(options: .displayInline, children: places), UIMenu(options: .displayInline, children: leave)]
            .filter { !$0.children.isEmpty }
    }
}

/// An empty view over the card that opens the menu.
struct CardMenuHost: UIViewRepresentable {
    let card: CardImage
    @Binding var lifted: Bool
    let elements: (_ run: @escaping (@escaping () -> Void) -> Void) -> [UIMenuElement]

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.addInteraction(UIContextMenuInteraction(delegate: context.coordinator))
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.host = self
        context.coordinator.environment = context.environment
    }

    /// The picture goes at once, as a private tab's may be locking; the rest waits, as SwiftUI is mid-update here.
    static func dismantleUIView(_ view: UIView, coordinator: Coordinator) {
        view.interactions.compactMap { $0 as? UIContextMenuInteraction }.forEach { $0.dismissMenu() }
        coordinator.dropPicture()
        DispatchQueue.main.async { coordinator.putBack() }
    }

    /// Puts a card still landing back at once, before the page grows out of it or the deck moves under it.
    static func finishLanding() {
        if let current = Coordinator.current, current.closing { current.putBack() }
    }

    final class Coordinator: NSObject, UIContextMenuInteractionDelegate {
        fileprivate static weak var current: Coordinator?
        fileprivate var host: CardMenuHost
        fileprivate var environment = EnvironmentValues()
        fileprivate private(set) var closing = false
        /// From the menu's opening until the card is back.
        private var open = false
        private var picture: UIHostingController<AnyView>?
        private var pending: [() -> Void] = []

        init(_ host: CardMenuHost) { self.host = host }

        func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                    configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
            UIContextMenuConfiguration(actionProvider: { [weak self] _ in
                guard let self else { return nil }
                return UIMenu(children: self.host.elements { [weak self] action in
                    guard let self, self.open else { return action() }
                    self.pending.append(action)
                })
            })
        }

        func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configuration: UIContextMenuConfiguration,
                                    highlightPreviewForItemWithIdentifier identifier: any NSCopying) -> UITargetedPreview? {
            emptyPreview(interaction)
        }

        func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configuration: UIContextMenuConfiguration,
                                    dismissalPreviewForItemWithIdentifier identifier: any NSCopying) -> UITargetedPreview? {
            emptyPreview(interaction)
        }

        /// Of the card's size, so the system leaves room for the card and tells where it goes.
        private func emptyPreview(_ interaction: UIContextMenuInteraction) -> UITargetedPreview? {
            guard let view = interaction.view, view.window != nil else { return nil }
            let parameters = UIPreviewParameters()
            parameters.backgroundColor = .clear
            parameters.shadowPath = UIBezierPath()
            let target = UIPreviewTarget(container: view, center: CGPoint(x: view.bounds.midX, y: view.bounds.midY))
            return UITargetedPreview(view: UIView(frame: view.bounds), parameters: parameters, target: target)
        }

        func contextMenuInteraction(_ interaction: UIContextMenuInteraction, willDisplayMenuFor configuration: UIContextMenuConfiguration,
                                    animator: (any UIContextMenuInteractionAnimating)?) {
            Self.current?.putBack()
            Self.current = self
            open = true
            closing = false
            guard let view = interaction.view else { return }
            // Made before the menu's views exist: made after, the card dimmed with the deck for a frame or two first.
            let picture = UIHostingController(rootView: AnyView(host.card.environment(\.self, environment)))
            picture.safeAreaRegions = []
            picture.view.backgroundColor = .clear
            picture.view.isUserInteractionEnabled = false
            picture.view.bounds = view.bounds
            picture.view.layoutIfNeeded()
            animator?.addAnimations { [self] in UIView.performWithoutAnimation { lift(picture, from: view) } }
            // Where the card goes is known a turn of the run loop later.
            DispatchQueue.main.async { [self] in
                guard !closing, let menu = self.picture?.view.superview, let platter = Self.platter(in: menu),
                      let place = platter.superview?.convert(platter.frame, to: menu) else { return }
                UIView.animate(springDuration: 0.35, bounce: 0.1) { move(to: place) }
            }
        }

        /// Puts the card over the dimming and under the menu. The menu's views are found by name, as UIKit offers
        /// no way to them; were they renamed, the menu would open over a card that stays in place.
        private func lift(_ picture: UIHostingController<AnyView>, from view: UIView) {
            guard open, !closing, self.picture == nil,
                  let menu = view.window?.subviews.last(where: { Self.name($0) == "_UIContextMenuContainerView" }),
                  let platters = menu.subviews.first(where: { Self.name($0) == "_UIContextMenuPlatterTransitionView" }) else { return }
            self.picture = picture
            menu.insertSubview(picture.view, belowSubview: platters)
            move(to: view.convert(view.bounds, to: menu))
            host.lifted = true
        }

        func contextMenuInteraction(_ interaction: UIContextMenuInteraction, willEndFor configuration: UIContextMenuConfiguration,
                                    animator: (any UIContextMenuInteractionAnimating)?) {
            closing = true
            guard let picture, let view = interaction.view, view.window != nil, let menu = picture.view.superview else {
                animator?.addCompletion { [self] in if closing { putBack() } }
                return
            }
            UIView.animate(withDuration: 0.25, delay: 0, options: .curveEaseOut) {
                self.move(to: view.convert(view.bounds, to: menu))
            } completion: { [self] _ in
                guard self.picture === picture else { return }
                host.lifted = false
                // The next card overlaps this one in the deck: it fades in rather than snapping over it.
                UIView.animate(withDuration: 0.1) { picture.view.alpha = 0 } completion: { [self] _ in
                    if self.picture === picture { putBack() }
                }
            }
        }

        /// The card is the deck's again, and what was picked in the menu happens.
        fileprivate func putBack() {
            guard open else { return }
            open = false
            closing = false
            dropPicture()
            if host.lifted { host.lifted = false }
            let actions = pending
            pending = []
            actions.forEach { $0() }
        }

        fileprivate func dropPicture() {
            picture?.view.removeFromSuperview()
            picture = nil
        }

        private func move(to place: CGRect) {
            guard let view = picture?.view, view.bounds.width > 0 else { return }
            let scale = place.width / view.bounds.width
            view.transform = CGAffineTransform(scaleX: scale, y: scale)
            view.center = CGPoint(x: place.midX, y: place.midY)
        }

        private static func name(_ view: UIView) -> String { String(describing: type(of: view)) }

        private static func platter(in view: UIView) -> UIView? {
            if name(view) == "_UIContentPlatterView" { return view }
            return view.subviews.lazy.compactMap { platter(in: $0) }.first
        }
    }
}
