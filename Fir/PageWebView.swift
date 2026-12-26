import WebKit

/// A tab's web view, which makes room for the keyboard. Fir sets a page's insets by hand, with the scroll view's own
/// adjustment off, and a field at the page's end stayed under the keys.
final class PageWebView: WKWebView {
    /// The system's find bar is up. It sits in the keyboard's window, so it comes and goes with the keyboard's frame.
    @objc dynamic private(set) var isFinding = false
    /// How much of the page the keyboard covers while the page or its find bar holds it.
    private var keyboardRoom: CGFloat = 0
    /// Where the keyboard last came to rest, in screen points.
    private var keyboard = CGRect.zero

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// What Fir's own bars cover.
    func setBarInsets(_ insets: UIEdgeInsets) {
        if obscuredContentInsets != insets { obscuredContentInsets = insets }
        // The scroll view needs the same insets, or a pull down at the top bounces back to zero and leaves the page
        // under the status bar. The keyboard goes only here: as an obscured inset it lifted fixed footers.
        var scrolling = insets
        scrolling.bottom = max(insets.bottom, keyboardRoom)
        if scrollView.contentInset != scrolling {
            scrollView.contentInset = scrolling
            scrollView.verticalScrollIndicatorInsets = scrolling
        }
    }

    @objc private func keyboardChanged(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        keyboard = frame
        makeRoom()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // A sheet grows to full height as its keyboard rises, after the keyboard's notice.
        if keyboardRoom > 0 { makeRoom() }
    }

    private func makeRoom() {
        var covered: CGFloat = 0
        // A keyboard floating over an iPad's page covers no edge of it.
        if let screen = window?.screen, keyboard.maxY >= screen.bounds.maxY - 1 {
            covered = max(0, bounds.maxY - convert(keyboard, from: screen.coordinateSpace).minY)
        }
        let finding = covered > 0 && findInteraction?.isFindNavigatorVisible == true
        if finding != isFinding { isFinding = finding }
        // Fir's search and sheets raise the keyboard over a page that must stay as it is.
        let holdsKeyboard = finding || scrollView.subviews.contains { $0.isFirstResponder }
        keyboardRoom = holdsKeyboard ? covered : 0
        setBarInsets(obscuredContentInsets)
    }
}
