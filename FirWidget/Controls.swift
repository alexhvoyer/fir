import SwiftUI
import WidgetKit

/// For Control Center, the Lock Screen and the Action Button.
struct SearchControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.khvoynitsky.browser.control.search") {
            ControlWidgetButton(action: SearchIntent()) {
                Label("Search", systemImage: "magnifyingglass")
            }
        }
        .displayName("Search")
        .description("Start a search in Fir.")
    }
}

/// The kind is the first one's: a new kind would drop the controls already placed.
struct NewTabControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.khvoynitsky.browser.control.newTab") {
            ControlWidgetButton(action: NewTabIntent()) {
                Label("New Tab", systemImage: "plus.square.on.square")
            }
        }
        .displayName("New Tab")
        .description("Open a new tab in Fir, as the New Tab setting has it.")
    }
}

struct NewPrivateTabControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.khvoynitsky.browser.control.newPrivateTab") {
            ControlWidgetButton(action: NewPrivateTabIntent()) {
                Label("New Private Tab", systemImage: "eyes")
            }
        }
        .displayName("New Private Tab")
        .description("Start a private search in Fir.")
    }
}
