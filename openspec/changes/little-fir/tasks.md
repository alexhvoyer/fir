# Tasks

## 1. Measure the preview

- [x] 1.1 Build a dbg-only preview backed by a `BrowserTab.makeWebView` web view and compare time to first paint and memory with today's `LinkPreviewController` on a phone (10 long presses each, same pages). Verify: numbers and the chosen path (full preview or bare preview plus one load on tap) written into design.md, dbg code removed.

## 2. Model: sheet pages

- [x] 2.1 Add `BrowserModel.sheetPages` (`SheetPage`: detached `BrowserTab`, target, source) and a helper returning every live page (`tabs` plus sheet pages). Verify: unit test that pushing a sheet page leaves `tabs` and the saved session unchanged.
- [x] 2.2 Add open-as-tab for both targets (workspace: `move(to:)`, append, select, same web view; This Tab: source tab loads the committed URL) and dismissal (pop; bottom clears all). Verify: unit tests for web view identity after a workspace open, This Tab adding no tab, and a private glance opening a private tab.
- [x] 2.3 Route glances through `sheetPages`: context-menu preview per task 1's decision, tap pushes a glance with the source tab's workspace as target, five at most, covered page pauses media. Verify: unit test for the five-page limit; simulator check of a glance over a glance.
- [x] 2.4 `SettingsKey.openLinksInSheet` (default true); `openLink` with it on clears sheets and glances and pushes one page with the existing workspace rule; a second link replaces it keeping a picked target; `firbrowser://open` uses the tab path. Verify: unit tests for switch on and off, private-in-front, and the replacement.
- [x] 2.5 Use the live-page helper in capture ending, media pausing, private locking (closes private sheet pages) and hidden-web-view cleanup; refuse camera and microphone for sheet pages. Verify: list of changed loops in the commit message; simulator check that a video in the sheet stops when Fir goes to the background.

## 3. Link sheet UI

- [x] 3.1 `LinkSheet` view replacing `GlanceView`: recursive presentation for the stack, detents `.fraction(0.8)` and `.large`, content interaction `.scrolls`, `.large` opens the top page as a tab, dismissal pops. Remove `GlanceView` and the glance-only parts of `LinkPreviewController`. Verify on the simulator: link from Notes opens in the sheet, swipe down keeps the deck and the page is in history, drag up makes it the front tab at the same scroll position.
- [ ] 3.2 Header: committed address capsule, `Menu` with emoji or first letter and an "Open in" picker (This Tab for glances, then workspaces; hidden for private glances and for links from other apps without Zen), `arrow.up.right` button. Verify on the simulator signed in and out, light and dark, in a regular and a private tab.
- [x] 3.3 Settings > Tabs: Open Links in a Sheet switch with a footer. Verify on the simulator that off opens links from other apps as tabs and glances still work.

## 4. Checks

- [x] 4.1 Run `fir-security-reviewer` and resolve findings. Verify: report with no open findings, or each answered.
- [x] 4.2 Phone checks, added to `docs/regression-checklist.md`: link from another app while search is open, with the app lock on, with a private tab in front, a second link while the sheet is up, a glance in a private tab, This Tab from a glance.
- [x] 4.3 Run /code-review on the diff and resolve findings.

## Workflow follow-up

- What's New entry with the TestFlight build.
- Archive the change after it ships.
