import Foundation

/// Every page and setting the main Settings search can find. Kept by hand, as SwiftUI can't list a view's controls:
/// a page or switch added or renamed goes here too.
@MainActor
enum SettingsIndex {
    struct Entry: Identifiable {
        let title: LocalizedStringResource
        let page: SettingsView.Page
        /// English search aids for words the title doesn't use.
        var synonyms: [String] = []
        /// False where the page hides the control, so search never offers what the page won't show.
        var shown: @MainActor (Context) -> Bool = { _ in true }
        var id: String { "\(page)/\(title.key)" }
    }

    /// The states that decide which controls the settings pages show.
    struct Context {
        var signedIn: Bool
        var sideColumn: Bool
        var blocksAds: Bool
    }

    /// Entries whose title or a synonym contains every word of `query`, title matches first, then page order.
    static func results(for query: String, in context: Context) -> [Entry] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        let shown = entries.filter { $0.shown(context) }
        let byTitle = shown.filter { matches($0.title, query) }
        let bySynonym = shown.filter { entry in
            !byTitle.contains { $0.id == entry.id }
                && words.allSatisfy { word in entry.synonyms.contains { $0.localizedStandardContains(word) } }
        }
        return byTitle + bySynonym
    }

    /// Whether the title, in the language on screen, contains every word of `query`.
    static func matches(_ title: LocalizedStringResource, _ query: String) -> Bool {
        // The keyboard types a curly apostrophe.
        let straight = { (text: String) in text.replacingOccurrences(of: "\u{2019}", with: "'") }
        let title = straight(String(localized: title)), query = straight(query)
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { title.localizedStandardContains($0) }
    }

    static let entries: [Entry] = [
        // General
        Entry(title: SettingsView.Page.general.title, page: .general),
        Entry(title: "Default Browser", page: .general, synonyms: ["default", "open links"]),
        Entry(title: "Collapse Toolbar on Scroll", page: .general, synonyms: ["hide bar", "address bar"]),
        Entry(title: "Address Bar Buttons", page: .general, synonyms: ["toolbar", "customize"]),
        Entry(title: "Haptics", page: .general, synonyms: ["vibration", "feedback", "taptic"]),
        Entry(title: "Full-Width Pages", page: .general, synonyms: ["camera column"], shown: { $0.sideColumn }),
        Entry(title: "Swipe Anywhere to Navigate", page: .general, synonyms: ["gesture", "back", "forward"]),
        Entry(title: "Open Search at Launch", page: .general, synonyms: ["keyboard", "start"]),
        Entry(title: "What's New After Updates", page: .general, synonyms: ["release notes"]),
        // Search
        Entry(title: SettingsView.Page.search.title, page: .search),
        Entry(title: "Search Engine", page: .search, synonyms: ["google", "duckduckgo", "default search", "keyword"]),
        Entry(title: "Add Search Engine", page: .search, synonyms: ["custom search"]),
        Entry(title: "Search Engine Suggestions", page: .search, synonyms: ["autocomplete"]),
        Entry(title: "Pages from History", page: .search, synonyms: ["suggestions"]),
        Entry(title: "Intelligence Search", page: .search, synonyms: ["ai", "answer", "apple intelligence"],
              shown: { _ in IntelligenceSearch.isSupported }),
        // Appearance
        Entry(title: SettingsView.Page.appearance.title, page: .appearance),
        Entry(title: "Theme", page: .appearance, synonyms: ["dark", "light", "mode"]),
        Entry(title: "Accent Color", page: .appearance, synonyms: ["tint", "colour"]),
        Entry(title: "App Icon", page: .appearance, synonyms: ["icon"]),
        // Sync
        Entry(title: SettingsView.Page.sync.title, page: .sync),
        Entry(title: "Sign In to Mozilla Account", page: .sync, synonyms: ["firefox account", "login", "account"],
              shown: { !$0.signedIn }),
        Entry(title: "Device Name", page: .sync, shown: { $0.signedIn }),
        Entry(title: "Open Tabs", page: .sync, synonyms: ["sync tabs"], shown: { $0.signedIn }),
        Entry(title: "History", page: .sync, synonyms: ["sync history"], shown: { $0.signedIn }),
        Entry(title: "Bookmarks", page: .sync, synonyms: ["sync bookmarks"], shown: { $0.signedIn }),
        Entry(title: "Zen Workspaces", page: .sync, synonyms: ["sync workspaces"], shown: { $0.signedIn }),
        Entry(title: "Passwords", page: .sync, synonyms: ["sync passwords"], shown: { $0.signedIn }),
        Entry(title: "Sync Now", page: .sync, shown: { $0.signedIn }),
        Entry(title: "Sign Out", page: .sync, synonyms: ["log out"], shown: { $0.signedIn }),
        // Workspaces
        Entry(title: SettingsView.Page.workspaces.title, page: .workspaces, shown: { $0.signedIn }),
        Entry(title: "Default Workspace", page: .workspaces, synonyms: ["space"], shown: { $0.signedIn }),
        Entry(title: "New Workspace", page: .workspaces, synonyms: ["space"], shown: { $0.signedIn }),
        // Tabs
        Entry(title: SettingsView.Page.tabs.title, page: .tabs),
        Entry(title: "New Tab", page: .tabs, synonyms: ["start page", "search sheet"]),
        Entry(title: "Bookmarks", page: .tabs, synonyms: ["start page"]),
        Entry(title: "Frequently Visited", page: .tabs, synonyms: ["start page", "top sites"]),
        Entry(title: "Recently Visited", page: .tabs, synonyms: ["start page"]),
        Entry(title: "Tabs Button", page: .tabs, synonyms: ["corner button"]),
        Entry(title: "Pull-Down Actions", page: .tabs, synonyms: ["gesture", "pull down"]),
        Entry(title: "Open Links in a Sheet", page: .tabs, synonyms: ["other apps", "glance"]),
        Entry(title: "Tab Overview", page: .tabs, synonyms: ["grid", "cards", "deck"]),
        Entry(title: "Order Tabs By", page: .tabs, synonyms: ["sort", "recently used"]),
        Entry(title: "Archive Tabs After", page: .tabs, synonyms: ["auto archive", "close old tabs"]),
        Entry(title: "Clear Tabs After", page: .tabs, synonyms: ["auto clear", "delete old tabs"]),
        Entry(title: "Archived Tabs", page: .tabs),
        // History, Passwords, Downloads
        Entry(title: "History", page: .history, synonyms: ["visited", "clear history"]),
        Entry(title: SettingsView.Page.passwords.title, page: .passwords, synonyms: ["logins"]),
        Entry(title: "Save and Fill Passwords", page: .passwords, synonyms: ["autofill", "keychain"]),
        Entry(title: SettingsView.Page.downloads.title, page: .downloads, synonyms: ["files"]),
        // Privacy & Security
        Entry(title: SettingsView.Page.privacy.title, page: .privacy),
        Entry(title: "Block Ads and Trackers", page: .privacy, synonyms: ["adblock", "content blocker"]),
        Entry(title: "Hide Cookie Pop-ups", page: .privacy, synonyms: ["cookie banner", "consent"], shown: { $0.blocksAds }),
        Entry(title: "Hide Annoyances", page: .privacy, synonyms: ["newsletter", "popups"], shown: { $0.blocksAds }),
        Entry(title: "Filter Lists", page: .privacy, synonyms: ["easylist", "regional"], shown: { $0.blocksAds }),
        Entry(title: "HTTPS-Only Mode", page: .privacy, synonyms: ["secure", "ssl"]),
        Entry(title: "Opening Other Apps", page: .privacy, synonyms: ["app links", "always open", "never open"]),
        Entry(title: "Global Privacy Control", page: .privacy, synonyms: ["gpc", "do not sell"],
              shown: { _ in if #available(iOS 27.0, *) { true } else { false } }),
        Entry(title: "Harden Private Tabs", page: .privacy, synonyms: ["lockdown", "incognito"],
              shown: { _ in if #available(iOS 26.4, *) { true } else { false } }),
        Entry(title: "Lock Private Tabs", page: .privacy, synonyms: ["face id", "incognito"]),
        Entry(title: "Lock Fir", page: .privacy, synonyms: ["face id", "passcode"]),
        Entry(title: "Remember History", page: .privacy, synonyms: ["history"]),
        Entry(title: "Clear Website Data", page: .privacy, synonyms: ["cookies", "cache"]),
        // Extensions
        Entry(title: "Extensions", page: .extensions, synonyms: ["add-ons", "addons", "dark reader"]),
    ]
}
