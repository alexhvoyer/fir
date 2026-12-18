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
- [ ] 3.2 Header: committed address capsule, `Menu` with emoji or first letter and an "Open in" picker (This Tab for glances, then workspaces; shown only with Zen and never for private glances), "..." actions menu, `arrow.up.right` button. Verify on the simulator signed in and out, light and dark, in a regular and a private tab.
- [x] 3.3 Settings > Tabs: Open Links in a Sheet switch with a footer. Verify on the simulator that off opens links from other apps as tabs and glances still work.

## 4. Checks

- [x] 4.1 Run `fir-security-reviewer` and resolve findings. Verify: report with no open findings, or each answered.
- [x] 4.2 Phone checks, added to `docs/regression-checklist.md`: link from another app while search is open, with the app lock on, with a private tab in front, a second link while the sheet is up, a glance in a private tab, This Tab from a glance.
- [x] 4.3 Run /code-review on the diff and resolve findings.

## 5. Long press opens the sheet

- [x] 5.1 Long press on a link opens a glance at once, no preview menu; remove `LinkPreviewController` and the commit handler. Verify on the simulator: long press opens the sheet, a plain tap navigates, a regular long press is in history and a private one is not.
- [x] 5.2 Header "..." menu: Open in This Tab (no workspace button), Open in New Tab, Open in Private Tab (regular only), Copy Link, Share. Verify on the simulator each action without Zen.
- [x] 5.3 Run /code-review and `fir-security-reviewer` on the change.
- [x] 5.4 iPad: the glance waits for the finger to lift where it went down; a dragged link opens nothing. Verify on the iPad simulator with a control: a plain long press still opens the sheet.
- [x] 5.5 Save Image in the "..." menu for a linked image, saved to Photos with add-only access. Verify on the simulator: a linked image saves, a text link has no Save Image.
- [x] 5.6 Run /code-review and `fir-security-reviewer` on 5.4 and 5.5.
- [x] 5.7 iPhone hold peek: a still hold on a link raises the sheet's top, the glance takes its place, a lift or move drops it. Verify on the simulator with a temporary delay before the glance, and that plain text shows no peek.
- [x] 5.8 Opening as a tab unfolds the sheet's picture onto the tab's page instead of a black frame and a blurred tab. Verify on the simulator frame by frame with the arrow.
- [x] 5.9 Run /code-review on 5.7 and 5.8.
- [x] 5.10 Owner's second pass: slower, higher peek that the glance waits for; expand by folding the header over the live page. Verify on the simulator frame by frame, and run /code-review.

## Workflow follow-up

- What's New entry with the TestFlight build.
- Archive the change after it ships.
