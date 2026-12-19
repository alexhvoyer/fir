# Proposal

## Why

Fir's settings are spread over eleven pages, and a switch like Haptics or Pull-Down Actions is hard to find without knowing which page holds it. Lens has a Search Settings field at the foot of its list; the owner picked this from the Lens comparison on 2026-12-19.

## What Changes

- The main Settings page gets a system search field (`.searchable`). On iOS 26 on iPhone the system places it at the bottom, as in Lens; on iPad it sits where the system puts it.
- Typing lists the settings that match, each with the page it lives on as a second line: switches, pickers and subpages, matched by their visible title and a few synonyms (for example "vibration" finds Haptics).
- Tapping a result opens that page through the existing navigation path, so Back and the edge swipe behave as they do today.
- An empty result shows the system's "No Results" view.
- The index is a hand-kept list of entries in code, one group per page, with the same localized titles the pages show.
- Not in this change: scrolling to and highlighting the matched row inside its page; searching the contents of History, Passwords, Downloads or the add-on list.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `settings`: adds a requirement for searching settings from the main page.

## Impact

- `Fir/SettingsView.swift`: `.searchable` on the root list, a results list in place of the sections while a query is typed.
- New `Fir/SettingsIndex.swift`: the entries (title, synonyms, page) and the match function.
- `FirTests`: unit tests for matching and for hidden controls.
- `docs/regression-checklist.md`: a check for the field, a result and Back.
- Pages added or switches renamed later must also update the index; the design notes how to keep that from drifting.
