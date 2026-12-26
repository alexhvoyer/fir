import SwiftUI
import UIKit

/// Confirms a quick action the same way everywhere: a capsule under the Dynamic Island, a haptic, and the same
/// words for VoiceOver.
@MainActor
enum ActionFeedback {
    /// A closed set, so page text can never reach the capsule.
    enum Kind: Equatable {
        case linkCopied, pinned, unpinned, bookmarked, unbookmarked, addedToEssentials, removedFromEssentials, imageSaved
        case appLinkBlocked

        var title: String {
            switch self {
            case .linkCopied: String(localized: "Link Copied")
            // Its own key: "Pinned" is also the section title, plural in Russian and Spanish.
            case .pinned: String(localized: "feedback.pinned", defaultValue: "Pinned")
            case .unpinned: String(localized: "Unpinned")
            case .bookmarked: String(localized: "Bookmark Added")
            case .unbookmarked: String(localized: "Bookmark Removed")
            case .addedToEssentials: String(localized: "Added to Essentials")
            case .removedFromEssentials: String(localized: "Removed from Essentials")
            case .imageSaved: String(localized: "Saved to Photos")
            case .appLinkBlocked: String(localized: "App Link Blocked")
            }
        }

        var symbol: String {
            switch self {
            case .linkCopied: "link"
            case .pinned: "pin.fill"
            case .unpinned: "pin.slash"
            case .bookmarked: "bookmark.fill"
            case .unbookmarked: "bookmark.slash"
            case .addedToEssentials: "star.fill"
            case .removedFromEssentials: "star.slash"
            case .imageSaved: "photo"
            case .appLinkBlocked: "nosign"
            }
        }
    }

    @Observable final class Shown {
        var kind: Kind?
        var id = 0
    }

    private static let shown = Shown()
    private static var window: UIWindow?
    private static var hideTask: Task<Void, Never>?

    static func show(_ kind: Kind) {
        UINotificationFeedbackGenerator().notificationOccurred(kind == .appLinkBlocked ? .error : .success)
        AccessibilityNotification.Announcement(kind.title).post()
        // Under the lock nothing about the app shows, not even this.
        guard !LockWindow.isShown, let window = prepareWindow() else { return }
        window.isHidden = false
        shown.id += 1
        let id = shown.id
        withAnimation(.snappy(duration: 0.3)) { shown.kind = kind }
        hideTask?.cancel()
        hideTask = Task {
            guard (try? await Task.sleep(for: .seconds(1.5))) != nil, shown.id == id else { return }
            withAnimation(.smooth(duration: 0.3)) { shown.kind = nil } completion: {
                if shown.id == id { window.isHidden = true }
            }
        }
    }

    static func copy(_ url: URL?) {
        guard let url else { return failed() }
        UIPasteboard.general.url = url
        show(.linkCopied)
    }

    /// The action did not happen: no capsule, only the error haptic.
    static func failed() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    /// A strip across the top, not the whole screen: a full-screen window would take over the status bar's style.
    private static func prepareWindow() -> UIWindow? {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let main = scene.windows.first(where: { $0.windowLevel == .normal }) else { return nil }
        let window = window ?? {
            let window = UIWindow(windowScene: scene)
            // Above sheets and menus, below the lock at `.alert + 1`.
            window.windowLevel = .alert
            window.isUserInteractionEnabled = false
            let host = UIHostingController(rootView: FeedbackCapsule(shown: shown))
            host.view.backgroundColor = .clear
            window.rootViewController = host
            Self.window = window
            return window
        }()
        window.frame = CGRect(x: 0, y: 0, width: main.bounds.width, height: main.safeAreaInsets.top + 64)
        window.overrideUserInterfaceStyle = main.traitCollection.userInterfaceStyle
        window.tintColor = main.tintColor
        return window
    }
}

private struct FeedbackCapsule: View {
    let shown: ActionFeedback.Shown
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let kind = shown.kind {
                Label(kind.title, systemImage: kind.symbol)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .id(shown.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    // VoiceOver hears the announcement; the capsule itself would be read twice.
                    .accessibilityHidden(true)
            }
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
