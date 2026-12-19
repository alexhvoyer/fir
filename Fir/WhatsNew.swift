import SwiftUI

/// The list shown once after an update. It has its own number: raise `list` and rewrite `items` only
/// when an update has something to tell, so most builds pass quietly.
enum WhatsNew {
    static let list = 7

    struct Item: Identifiable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    @MainActor static var items: [Item] {
        [
            Item(symbol: "keyboard", title: String(localized: "Search above the keyboard"),
                 detail: String(localized: "Search opens right on the keyboard, with your page behind it.")),
            Item(symbol: "eye", title: String(localized: "Glance at a link"),
                 detail: String(localized: "Touch and hold a link to look at it without leaving the page.")),
            Item(symbol: "rectangle.bottomhalf.inset.filled", title: String(localized: "Links in a sheet"),
                 detail: String(localized: "Links from other apps open over your page; pull up to keep the tab.")),
            Item(symbol: "square.on.square", title: String(localized: "Menu on the card"),
                 detail: String(localized: "Touch and hold a tab card to pin, bookmark or share it.")),
            Item(symbol: "gearshape", title: String(localized: "Search in Settings"),
                 detail: String(localized: "Find any setting from the field at the foot of Settings.")),
            Item(symbol: "leaf", title: String(localized: "Fir green"),
                 detail: String(localized: "Pine accent by default; System leaves Fir without a colour.")),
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
