import SwiftUI
import WidgetKit

/// Home and Lock Screen widgets that open Fir straight into search, a private tab or voice search.
@main
struct FirWidgets: WidgetBundle {
    var body: some Widget {
        SearchWidget()
        SearchControl()
        NewTabControl()
        NewPrivateTabControl()
        DownloadLiveActivity()
    }
}

struct SearchWidget: Widget {
    var body: some WidgetConfiguration {
        // The app's first name: a new kind would drop the widgets already placed.
        StaticConfiguration(kind: "dev.khvoynitsky.ZenTabs.search", provider: Provider()) { _ in
            SearchWidgetView()
        }
        .configurationDisplayName("Search")
        .description("Search, open a private tab or search by voice in Fir.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

/// Nothing changes over time, so a single entry that never refreshes.
struct Provider: TimelineProvider {
    struct Entry: TimelineEntry { let date: Date }

    func placeholder(in context: Context) -> Entry { Entry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(date: .now)], policy: .never))
    }
}

struct SearchWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "magnifyingglass").font(.title2.weight(.semibold))
                }
            case .systemMedium:
                VStack(alignment: .leading) {
                    SprigMark().frame(width: 34, height: 34)
                    Spacer()
                    HStack(spacing: 8) {
                        search
                        privateTab.frame(width: 44)
                        voice.frame(width: 44)
                    }
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    SprigMark().frame(width: 34, height: 34)
                    Spacer(minLength: 0)
                    search
                    HStack(spacing: 8) {
                        privateTab
                        voice
                    }
                }
            }
        }
        // Beside the buttons, and on the Lock Screen, a tap searches.
        .widgetURL(URL(string: "firbrowser://search"))
        .containerBackground(for: .widget) {
            Palette.field
        }
    }

    private var search: some View {
        Button(intent: SearchIntent()) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                Text("Search").lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            // The system's grey, as in a search field: .secondary here would be a pale pine.
            .foregroundStyle(Color.secondary)
            .padding(.horizontal, 14)
            .modifier(Capsuled())
        }
        .buttonStyle(.plain)
    }

    private var privateTab: some View {
        Button(intent: NewPrivateTabIntent()) {
            Image(systemName: "eyes").modifier(Capsuled())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New Private Tab")
    }

    private var voice: some View {
        Button(intent: VoiceSearchIntent()) {
            Image(systemName: "microphone").modifier(Capsuled())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Voice Search")
    }
}

/// One look for the three: a filled capsule as wide as its place.
private struct Capsuled: ViewModifier {
    @Environment(\.widgetFamily) private var family

    func body(content: Content) -> some View {
        content
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Palette.pine)
            .frame(maxWidth: .infinity)
            .frame(height: family == .systemSmall ? 38 : 44)
            .background(.fill.secondary, in: .capsule)
            .contentShape(.capsule)
    }
}
