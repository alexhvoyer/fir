# Design

## Context

`SettingsView` is a `NavigationStack(path:)` over a `List` of page links; each page is a value of `SettingsView.Page` (general, search, appearance, sync, workspaces, tabs, history, passwords, downloads, privacy, extensions). The settings spec ties the sheet's dismiss lock to the path depth, so any new way into a page must push a `Page` value. The pages' switches live in several files: `SettingsView.swift` (General, Search, Appearance, Sync, Address Bar Buttons), `PrivacySettingsView.swift`, `TabArchive.swift` (Tabs), `SpacesViews.swift` (Workspaces), `ExtensionsSettingsView.swift`.

## Goals / Non-Goals

**Goals:**
- Only system pieces: `.searchable`, `List`, `NavigationLink(value:)`, `ContentUnavailableView.search`.
- Results open pages through the same path as the rows, so the dismiss lock and edge swipe keep working.

**Non-Goals:**
- Pushing below a page (Address Bar Buttons, a search engine, an add-on): such entries open their parent page.
- Searching on any page but the main one.

## Decisions

**A hand-kept index, not one read from the views.** `SettingsIndex` holds entries `(title: LocalizedStringResource, synonyms: [String], page: Page, shown: condition)`. SwiftUI offers no way to list the controls a view contains, and walking the accessibility tree would need every page built first. Alternative rejected: deriving the list from `Page` alone (only page names would match, which misses the point: finding Haptics).

**Same localized strings as the views.** Each title is the same key the control uses, so the String Catalog keeps one translation and a result reads exactly like the row it leads to. Synonyms are English search aids, kept short.

**Conditions travel with entries.** Entries for pages hidden in some states (Workspaces when signed out) carry a condition evaluated against `AccountService`, so search never offers a page the main list hides.

**Matching.** Fold case and diacritics (`localizedStandardContains` on the localized title and each synonym), order results by title match first, then synonym match, then page order. A query of only spaces shows the sections.

**Results replace the sections.** While `query` is not empty, the `List` shows one section of result rows (title, page name as secondary text, the page's icon) built with `NavigationLink(value: page)`. Keeping the query in `@State` on `SettingsView` means Back from a page returns to the same results.

## Risks / Trade-offs

- [The index drifts as settings are added or renamed.] The index's doc comment says a new or renamed switch goes there too, and the regression checklist names switches to search for. A String Catalog check was dropped: the catalog is filled by Xcode builds, so new strings are missing from it until then and the test would fail on them.
- [On iPhone the system bottom search field may sit over the last rows in the sheet.] The system insets the list for it; verify on the simulator at the smallest detent and on the phone.
- [A result for a parent page does not show where the switch is.] Accepted for the first version; highlighting is a listed follow-up.
