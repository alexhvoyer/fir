# Tasks

## 1. Confirmations

- [x] 1.1 Add `ActionFeedback` with the fixed set of cases, a pass-through `UIWindow` at `.alert` level with the glass capsule, the haptic and the VoiceOver announcement. Verify on the simulator: the capsule shows above an open page menu sheet and over the keyboard, touches pass through it, and it never shows over the app lock (lock a private tab and trigger a copy from a dbg launch argument, then remove the dbg code).
- [x] 1.2 Route Copy Link, Pin and Unpin, bookmark add and remove, essentials add and remove, and Save Image through `ActionFeedback` in `PageSheet`, `LinkSheet`, `TabMenuItems`, the tile and start page context menus, and `BookmarksView`; remove the per-place checkmark and haptics they replace. Verify: grep shows no other success haptic for these actions; each one checked once on the simulator.

## 2. Card menu

- [x] 2.1 Add the top row (`ControlGroup`: Pin, Bookmark, `ShareLink`) to `TabMenuItems`, following today's rules for each item. Verify on the simulator: the grid menu shows the row for a regular tab, and no Bookmark for a private tab.
- [x] 2.2 Put `.contextMenu` with a rounded preview shape on the deck card picture, and remove `TitleMenu` from tab cards; the folder name keeps its menu. Verify with the animation-check gestures on the simulator, recorded: sideways swipe, close by swiping up, open by pulling down (finish, call off, flick each), and a long press lifting the card alone. If the menu takes drags, switch to `UIContextMenuInteraction` and record why in design.md.

## 3. Search panel

- [x] 3.1 Measure the baseline: FrameMeter on the phone, opening search 10 times from + and 10 times from the address in Search Sheet style. Verify: numbers written into design.md.
- [x] 3.2 Replace `NewTabView`'s `inline` flag with a layout (sheet, bar, panel) and one decision function in `BrowserView` for mode, style and orientation; move the Intelligence Search hand-off and `TileZoom.sheetGone()` into one close path that both the sheet and the overlays call. Verify: unit tests for the decision function (both styles, upright and on its side, iPad); no behaviour change on the simulator in Start Page style.
- [x] 3.3 Build the panel layout: dim layer that closes on a tap, glass card with the start page and the results, field above the keyboard, close on Cancel, Return, keyboard hide, result or tile. Verify on the simulator in light and dark: new tab from +, from swipe past the last tab, address edit, New Private Tab quick action (opens private), a keyword search, Intelligence Search, and turning the phone with the panel up.
- [x] 3.4 Add the panel drag (keyboard held while the finger is down, commit past a threshold or on a flick, spring back otherwise). Verify with the animation-check gestures, recorded: finish, call off, flick.
- [x] 3.5 Measure the panel on the phone exactly as in 3.1. Verify: numbers next to the baseline in design.md, and shown to the owner before the sheet path on upright iPhones is dropped.

## 4. Checks

- [x] 4.1 Update `FirUITests` queries that open search through the sheet, and run the smoke suite on its own erased simulator. Verify: suite passes. Done 2026-12-19: no query needed a change, since the tests find the field by its label, which the panel keeps; 11 of 11 passed.
- [x] 4.2 Add the panel, card menu and capsule checks to `docs/regression-checklist.md`, including the iPad sheet and a link sheet copy.
- [x] 4.3 Run `fir-security-reviewer` (search, private tabs, lock, a new window) and /code-review, and resolve their findings. Verify: each finding fixed or answered.
- [x] 4.4 Update memories and specs that name the search sheet as the phone's search (`zentabs-search-recede`, `zentabs-search-sheet-drag`, `zentabs-perf-measurements`). Verify: `openspec validate lens-polish` passes.
