import SwiftUI

/// The user's answers to a page opening another app, kept on this iPhone per URL scheme, and per site for web links
/// an app takes. Private tabs neither read nor write them.
@MainActor @Observable
final class AppLinks {
    static let shared = AppLinks()

    enum Answer: String, CaseIterable { case always, never }
    enum Choice { case once, always, never }
    /// For a web link `refuse` means its page loads in Fir.
    enum Decision: Equatable { case open, refuse, ask([Choice]) }

    private(set) var answers = load(key)
    private(set) var siteAnswers = load(siteKey)
    /// Sites an app here took a link of: iOS tells only by opening one, so Fir asks from the second link on.
    @ObservationIgnored private var appSites = Set(UserDefaults.standard.stringArray(forKey: appSitesKey) ?? [])

    private static let key = "appLinks"
    private static let siteKey = "webAppLinks"
    static let appSitesKey = "sitesWithApps"

    private static func load(_ key: String) -> [String: Answer] {
        let saved = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return saved.compactMapValues(Answer.init)
    }

    /// iOS confirms a call itself, so a tapped one opens at once, and one saved answer couldn't fit both cases.
    nonisolated private static let calls: Set = ["tel", "facetime", "facetime-audio"]
    /// The App Store, app installs, shortcuts and system settings: with a saved Always any site could go there.
    nonisolated private static let alwaysAsk: Set = [
        "itms", "itmss", "itms-apps", "itms-appss", "itms-services", "itms-beta",
        "marketplace-kit", "shortcuts", "workflow", "app-prefs", "app-settings", "prefs",
    ]

    /// The same for the web links those apps take.
    nonisolated private static let alwaysAskSites: Set = [
        "apps.apple.com", "itunes.apple.com", "testflight.apple.com", "icloud.com",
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

    nonisolated static func decideWeb(_ site: String, saved: Answer?, hasApp: Bool, isPrivate: Bool,
                                      mayOpenUnasked: Bool) -> Decision {
        if isPrivate { return hasApp || saved != nil ? .ask([.once]) : .refuse }
        if saved == .never { return .refuse }
        let known = hasApp || saved == .always, asksAlways = alwaysAskSites.contains(site)
        if mayOpenUnasked, !known || saved == .always && !asksAlways { return .open }
        return known ? .ask(asksAlways ? [.once, .never] : [.once, .always, .never]) : .refuse
    }

    /// The host without what only marks the same site's phone version. Not the registrable domain:
    /// maps.apple.com and music.apple.com are different apps.
    nonisolated static func site(_ url: URL) -> String? {
        guard ["http", "https"].contains(url.scheme?.lowercased()), let host = url.host()?.lowercased(), !host.isEmpty else { return nil }
        let labels = host.split(separator: ".")
        guard labels.count > 2, ["www", "m", "mobile"].contains(labels[0]) else { return host }
        return labels.dropFirst().joined(separator: ".")
    }

    nonisolated static func allowsAlways(_ scheme: String) -> Bool { !alwaysAsk.contains(scheme) }
    nonisolated static func allowsAlways(site: String) -> Bool { !alwaysAskSites.contains(site) }

    /// A page picks the scheme, so a long one could push the question off the dialog.
    nonisolated static func label(_ scheme: String) -> String {
        scheme.count > 30 ? scheme.prefix(30) + "…" : scheme
    }

    /// The end of a host names its owner, so a long one loses its start.
    nonisolated static func siteLabel(_ site: String) -> String {
        site.count > 40 ? "…" + site.suffix(40) : site
    }

    /// nil forgets the answer, so Fir asks again.
    func save(_ answer: Answer?, for scheme: String) {
        answers[scheme] = answer
        UserDefaults.standard.set(answers.mapValues(\.rawValue), forKey: Self.key)
    }

    func save(_ answer: Answer?, forSite site: String) {
        siteAnswers[site] = answer
        UserDefaults.standard.set(siteAnswers.mapValues(\.rawValue), forKey: Self.siteKey)
    }

    func hasApp(_ site: String) -> Bool { appSites.contains(site) }

    /// The note tells the site was visited: with Remember History off it stays in memory.
    func note(_ site: String, hasApp: Bool) {
        guard hasApp != appSites.contains(site) else { return }
        if hasApp { appSites.insert(site) } else { appSites.remove(site) }
        guard UserDefaults.standard.bool(forKey: SettingsKey.rememberHistory, default: true) else { return }
        UserDefaults.standard.set(Array(appSites), forKey: Self.appSitesKey)
    }

    /// With the history that could have shown the visits.
    func forgetAppSites() {
        appSites = []
        UserDefaults.standard.removeObject(forKey: Self.appSitesKey)
    }

    /// False if no app here takes the link; then nothing happens.
    func openWeb(_ url: URL) async -> Bool {
        await UIApplication.shared.open(url, options: [.universalLinksOnly: true])
    }
}

/// Settings > Privacy & Security > Opening Other Apps.
struct AppLinksView: View {
    private let links = AppLinks.shared

    var body: some View {
        let schemes = links.answers.keys.sorted()
        let sites = links.siteAnswers.keys.sorted()
        List {
            if !sites.isEmpty {
                Section {
                    ForEach(sites, id: \.self) { site in
                        row(AppLinks.siteLabel(site), allowsAlways: AppLinks.allowsAlways(site: site),
                            answer: Binding(get: { links.siteAnswers[site] ?? .never }, set: { links.save($0, forSite: site) }))
                    }
                    .onDelete { $0.map { sites[$0] }.forEach { links.save(nil, forSite: $0) } }
                } header: {
                    Text("Websites")
                } footer: {
                    if schemes.isEmpty { footer }
                }
            }
            if !schemes.isEmpty {
                Section {
                    ForEach(schemes, id: \.self) { scheme in
                        row(AppLinks.label(scheme), allowsAlways: AppLinks.allowsAlways(scheme),
                            answer: Binding(get: { links.answers[scheme] ?? .never }, set: { links.save($0, for: scheme) }))
                    }
                        .onDelete { $0.map { schemes[$0] }.forEach { links.save(nil, for: $0) } }
                } header: {
                    Text("Link Types")
                } footer: {
                    footer
                }
            }
        }
        .overlay {
            if schemes.isEmpty, sites.isEmpty {
                ContentUnavailableView("No Saved Answers", systemImage: "arrow.up.forward.app",
                                       description: Text("Fir asks when a page opens another app, except the first time a website's link does. Answers you choose to keep show up here."))
            }
        }
        .navigationTitle("Opening Other Apps")
    }

    private var footer: some View {
        Text("Always Open lets any site open that app without asking. Delete an answer to be asked again. Private tabs always ask.")
    }

    @ViewBuilder private func row(_ label: String, allowsAlways: Bool, answer: Binding<AppLinks.Answer>) -> some View {
        if allowsAlways {
            Picker(label, selection: answer) {
                Text("Always Open").tag(AppLinks.Answer.always)
                Text("Never Open").tag(AppLinks.Answer.never)
            }
        } else {
            LabeledContent(label, value: String(localized: "Never Open"))
        }
    }
}
