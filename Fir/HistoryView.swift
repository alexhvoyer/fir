import SwiftUI

/// Visited pages from this iPhone and, through Sync, from Zen; grouped by day, newest first.
struct HistoryView: View {
    let onOpen: () -> Void
    @Environment(BrowserModel.self) private var browser
    @Environment(AccountService.self) private var account
    @State private var entries: [HistoryStore.Entry] = []
    @State private var query = ""
    /// The search `entries` answers; the field can be ahead of it.
    @State private var shownQuery = ""
    @State private var confirmClear = false

    var body: some View {
        List {
            ForEach(days, id: \.day) { group in
                Section(Self.title(for: group.day)) {
                    ForEach(group.entries) { entry in
                        Button { open(entry) } label: { row(entry) }
                            .foregroundStyle(.primary)
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { delete(entry) }.tint(.red)
                            }
                    }
                }
            }
        }
        .overlay {
            if entries.isEmpty {
                if shownQuery.isEmpty {
                    ContentUnavailableView("No History", systemImage: "clock")
                } else {
                    ContentUnavailableView.search(text: shownQuery)
                }
            }
        }
        .searchable(text: $query)
        .navigationTitle("History")
        .toolbar {
            Button("Clear", role: .destructive) { confirmClear = true }.disabled(entries.isEmpty && shownQuery.isEmpty)
        }
        .confirmationDialog("Clear History", isPresented: $confirmClear, titleVisibility: .visible) {
            ForEach(ClearSpan.allCases, id: \.self) { span in
                Button(span.name, role: .destructive) { clear(span) }
            }
        } message: {
            Text(account.isSignedIn ? "With history sync on, this can also clear it in Zen." : "")
        }
        // One task for every cause, so a later load cancels the earlier one.
        .task(id: Source(query: query, synced: account.lastSynced, deletions: HistoryDeletions.shared.count)) { await reload() }
    }

    /// What the list is read from; a sync may bring in Zen's visits.
    private struct Source: Equatable {
        let query: String
        let synced: Date?
        let deletions: Int
    }

    private var days: [(day: Date, entries: [HistoryStore.Entry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date ?? .distantPast) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    private static func title(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Today") }
        if calendar.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private func row(_ entry: HistoryStore.Entry) -> some View {
        HStack(spacing: 12) {
            SiteIcon(host: entry.url.host(), size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title.isEmpty ? entry.url.absoluteString : entry.title).lineLimit(1)
                Text(entry.url.host() ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if entry.isRemote {
                Image(systemName: "laptopcomputer").font(.caption).foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.primary)
    }

    private func reload() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        let search = Task.detached(priority: .userInitiated) { HistoryStore.shared?.recent(matching: text) ?? [] }
        let found = await withTaskCancellationHandler { await search.value } onCancel: { search.cancel() }
        // A later load has started; this answer is out of date.
        guard !Task.isCancelled else { return }
        (entries, shownQuery) = (found, text)
    }

    private func open(_ entry: HistoryStore.Entry) {
        browser.open(entry.url)
        onOpen()
    }

    private func delete(_ entry: HistoryStore.Entry) {
        entries.removeAll { $0.url == entry.url }
        let text = shownQuery
        Task {
            let urls = await Task.detached(priority: .userInitiated) { HistoryStore.shared?.delete(entry, matching: text) }.value
            browser.forgetTabHistory(of: urls ?? [entry.url])
        }
    }

    private func clear(_ span: ClearSpan) {
        CameraClearance.shared.forget()
        let start = span.start
        browser.forgetTabHistory(since: start)
        Task.detached(priority: .userInitiated) {
            if let start { HistoryStore.shared?.deleteVisits(since: start) } else { HistoryStore.shared?.deleteAll() }
        }
    }
}

/// How far back Clear History goes: the last few minutes, today, or all of it.
private enum ClearSpan: CaseIterable {
    case quarterHour, halfHour, hour, today, all

    var name: LocalizedStringKey {
        switch self {
        case .quarterHour: "Last 15 Minutes"
        case .halfHour: "Last 30 Minutes"
        case .hour: "Last Hour"
        case .today: "Today"
        case .all: "All History"
        }
    }

    /// Nil clears everything.
    var start: Date? {
        switch self {
        case .quarterHour: .now.addingTimeInterval(-15 * 60)
        case .halfHour: .now.addingTimeInterval(-30 * 60)
        case .hour: .now.addingTimeInterval(-60 * 60)
        case .today: Calendar.current.startOfDay(for: .now)
        case .all: nil
        }
    }
}
