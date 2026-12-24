import UIKit

/// The system's copy of a glass button whose menu has just closed. It stays over the whole window for about
/// a second, while the button itself is hidden.
@MainActor
enum LeavingMenu {
    /// Shrinks the copy away in its button's place as that button's screen leaves. Its views are found by
    /// name: were they renamed, the copy would only stay its second.
    ///
    /// `atOnce` when that button was tapped: pressed, its glass flew off across the screen while shrinking.
    static func hide(atOnce: Bool = false) {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              isLeaving(in: window) else { return }
        // Never shown again: the system removes them with the menu, and the next menu gets its own.
        let copies = window.subviews.filter { name($0) == "_UIMorphAnimationContainerView" && $0.transform == .identity }
        if atOnce { return copies.forEach { $0.isHidden = true } }
        // Not a fade: the morph ignores alpha.
        UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn) {
            for copy in copies {
                let button = place(in: copy), middle = CGPoint(x: copy.bounds.midX, y: copy.bounds.midY)
                copy.transform = CGAffineTransform(translationX: (button.x - middle.x) * 0.99, y: (button.y - middle.y) * 0.99)
                    .scaledBy(x: 0.01, y: 0.01)
            }
        } completion: { _ in
            copies.forEach { $0.isHidden = true }
        }
    }

    /// The full-screen copy draws the button in its innermost view, already at the place it is heading for.
    private static func place(in copy: UIView) -> CGPoint {
        var inner = copy
        while let next = inner.subviews.first { inner = next }
        return inner.convert(CGPoint(x: inner.bounds.midX, y: inner.bounds.midY), to: copy)
    }

    /// A menu on its way out lets touches through; an open one takes them all.
    private static func isLeaving(in window: UIWindow) -> Bool {
        guard let menu = window.subviews.last(where: { name($0) == "_UIContextMenuContainerView" }) else { return false }
        return menu.hitTest(CGPoint(x: menu.bounds.midX, y: 1), with: nil) == nil
    }

    private static func name(_ view: UIView) -> String { String(describing: type(of: view)) }
}
