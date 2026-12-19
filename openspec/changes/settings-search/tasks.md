# Tasks

## 1. Index

- [x] 1.1 List every switch, picker and subpage link on each settings page, including controls built with `Toggle(isOn:) { ... }` or shown only in some states, and write them into a new `Fir/SettingsIndex.swift` as entries (title key, synonyms, page, condition), with the match function from design.md. Run `xcodegen generate -q`. Verify: a grep of `Toggle(`, `Picker(` and `NavigationLink(` in the settings files finds no title missing from the index.
- [x] 1.2 Add `FirTests/SettingsIndexTests.swift`: "haptics" and "vibration" find Haptics on General, case is ignored, every word must match, a query of spaces finds nothing, hidden controls are not offered, entries are unique. Verify: the tests pass on the unit-test simulator.

## 2. Search field

- [x] 2.1 Put `.searchable` on the root settings `List`; while the query is not empty, show the results section (title, page as secondary text, page icon, `NavigationLink(value:)`) or `ContentUnavailableView.search`; hide entries whose condition is false. Verify on the simulator: type "haptics", open the result, swipe back from the edge (results kept, Settings open), clear the field (sections back), type nonsense (no-results view), signed out shows no Workspaces results.
- [x] 2.2 Check the field's place and the list's inset on an upright iPhone, at the sheet's height, and on the iPad simulator, in light and dark. Verify: screenshots; the last row is reachable above the field.

## 3. Checks

- [x] 3.1 Add the settings search check to `docs/regression-checklist.md` and run /code-review on the change. Verify: findings fixed or answered; `openspec validate settings-search` passes.
