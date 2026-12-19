import SwiftUI

/// The list shown once after an update. It has its own number: raise `list` and rewrite `items` only
/// when an update has something to tell, so most builds pass quietly.
enum WhatsNew {
    static let list = 6

    struct Item: Identifiable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    @MainActor static var items: [Item] {
        [
            Item(symbol: "arrow.down", title: String(localized: "Pull down for actions"),
                 detail: String(localized: "Pull a page down and slide to New Tab, Reload or Close Tab.")),
            Item(symbol: "moon.zzz", title: String(localized: "Unload other tabs"),
                 detail: String(localized: "Free memory from the tabs button; a moon marks unloaded tabs.")),
            Item(symbol: "square.grid.2x2", title: String(localized: "A default workspace"),
                 detail: String(localized: "Links from other apps open in the Zen workspace you pick.")),
            Item(symbol: "xmark.square", title: String(localized: "Clear a workspace"),
                 detail: String(localized: "Close All empties a Zen workspace and keeps its pins.")),
            Item(symbol: "puzzlepiece.extension", title: String(localized: "Extensions at hand"),
                 detail: String(localized: "Put one in the page menu or as an address bar button.")),
            Item(symbol: "ipad", title: String(localized: "Pins column on iPad"),
                 detail: String(localized: "Essentials and pins stand beside the deck when upright too.")),
        ]
    }

    /// Onboarding has to be behind the user: a new install hears about everything there.
    static var isDue: Bool {
        let defaults = UserDefaults.standard
        return defaults.bool(forKey: SettingsKey.onboardingDone)
            && defaults.bool(forKey: SettingsKey.whatsNew, default: true)
            && defaults.integer(forKey: SettingsKey.whatsNewSeen) < list
    }

    static func markSeen() {
        UserDefaults.standard.set(list, forKey: SettingsKey.whatsNewSeen)
    }
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 32) {
                    Text("What's New").font(.brandHeading(.largeTitle))
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(WhatsNew.items) { FeatureRow($0.symbol, $0.title, $0.detail) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 24)
                .padding(.top, 48)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button {
                dismiss()
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.glassProminent)
            .modifier(ProminentLabel())
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
    }
}
