import SwiftUI

/// The user's answers to a page opening another app, kept per URL scheme on this iPhone. Private tabs neither read
/// nor write them.
@MainActor @Observable
final class AppLinks {
    static let shared = AppLinks()

    enum Answer: String, CaseIterable { case always, never }
    enum Choice { case once, always, never }
    enum Decision: Equatable { case open, refuse, ask([Choice]) }

    private(set) var answers: [String: Answer] = {
        let saved = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return saved.compactMapValues(Answer.init)
    }()

    private static let key = "appLinks"

    /// iOS confirms a call itself, so a tapped one opens at once, and one saved answer couldn't fit both cases.
    nonisolated private static let calls: Set = ["tel", "facetime", "facetime-audio"]
    /// The App Store, app installs, shortcuts and system settings: with a saved Always any site could go there.
    nonisolated private static let alwaysAsk: Set = [
        "itms", "itmss", "itms-apps", "itms-appss", "itms-services", "itms-beta",
        "marketplace-kit", "shortcuts", "workflow", "app-prefs", "app-settings", "prefs",
    ]

    /// `mayOpenUnasked` is false once a page used up its one open since the user's last tap or load.
    nonisolated static func decide(_ scheme: String, saved: Answer?, isPrivate: Bool, tapped: Bool,
                                   mayOpenUnasked: Bool) -> Decision {
        if calls.contains(scheme) { return tapped ? .open : .ask([.once]) }
        if isPrivate { return .ask([.once]) }
        if saved == .never { return .refuse }
        if saved == .always, mayOpenUnasked, allowsAlways(scheme) { return .open }
        return .ask(allowsAlways(scheme) ? [.once, .always, .never] : [.once, .never])
    }

    nonisolated static func allowsAlways(_ scheme: String) -> Bool { !alwaysAsk.contains(scheme) }

    /// A page picks the scheme, so a long one could push the question off the dialog.
    nonisolated static func label(_ scheme: String) -> String {
        scheme.count > 30 ? scheme.prefix(30) + "…" : scheme
    }

    /// nil forgets the answer, so Fir asks again.
    func save(_ answer: Answer?, for scheme: String) {
        answers[scheme] = answer
        UserDefaults.standard.set(answers.mapValues(\.rawValue), forKey: Self.key)
    }
}

/// Settings > Privacy & Security > Opening Other Apps.
struct AppLinksView: View {
    private let links = AppLinks.shared

    var body: some View {
        let schemes = links.answers.keys.sorted()
        List {
            if !schemes.isEmpty {
                Section {
                    ForEach(schemes, id: \.self, content: row)
                        .onDelete { $0.map { schemes[$0] }.forEach { links.save(nil, for: $0) } }
                } footer: {
                    Text("Always Open lets any site open that app without asking. Delete an answer to be asked again. Private tabs always ask.")
                }
            }
        }
        .overlay {
            if schemes.isEmpty {
                ContentUnavailableView("No Saved Answers", systemImage: "arrow.up.forward.app",
                                       description: Text("Fir asks each time a page opens another app. Answers you choose to keep show up here."))
            }
        }
        .navigationTitle("Opening Other Apps")
    }

    @ViewBuilder private func row(_ scheme: String) -> some View {
        if AppLinks.allowsAlways(scheme) {
            Picker(AppLinks.label(scheme), selection: Binding(get: { links.answers[scheme] ?? .never },
                                                              set: { links.save($0, for: scheme) })) {
                Text("Always Open").tag(AppLinks.Answer.always)
                Text("Never Open").tag(AppLinks.Answer.never)
            }
        } else {
            LabeledContent(AppLinks.label(scheme), value: String(localized: "Never Open"))
        }
    }
}
