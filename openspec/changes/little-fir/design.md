# Design

## Context

Links from other apps reach `onOpenURL` in `FirApp.swift`, which calls `BrowserModel.openLink`. That picks the workspace (`defaultSpace`, else the front tab's, never private) and calls `open(_:in:)`. The share extension's Open in Fir calls the same `openLink`.

Glances today: a link's context-menu preview is a `LinkPreviewController` (a bare `WKWebView` plus an address strip that waits for commits). Tapping the preview moves that controller into a sheet (`GlanceView`, `BrowserModel.glances`, at most five, each over the last). Its web view is not made by `BrowserTab.makeWebView`, so it has no content blocker, add-ons, password autofill or camera clearance; links it must not handle are handed to the source tab. Open in New Tab and Open both load the URL again.

All regular workspaces use `WKWebsiteDataStore.default()`; only the private space has its own store. `BrowserTab.move(to:)` changes a tab's workspace.

## Goals / Non-Goals

**Goals:**
- One sheet component and one model entry for glances and links from other apps.
- The sheet's page is a `BrowserTab` from the first load; becoming a tab is a move, not a reload.

**Non-Goals:**
- Per-workspace cookies or containers.
- Changing the context-menu actions (Open in New Tab, Open in Private Tab).

## Decisions

**The sheet hosts detached `BrowserTab`s.** `BrowserModel.sheetPages: [SheetPage]` replaces `glances`. A `SheetPage` holds a `BrowserTab` not in `tabs`, its `source` tab (nil for a link from another app and for glances over one), a `target` (`.thisTab` or `.space(id)`) and the `home` target it started with. The sheet tab's `spaceID` follows the target, so links it opens in new tabs land in the same workspace. Opening as a tab: for a workspace, `move(to:)`, append, select; for This Tab, the source tab loads the page's committed URL (a reload, as Open does today, since a tab cannot swap its web view). Then `sheetPages` is cleared.
- Alternative: keep `LinkPreviewController` and move its web view into a tab. Rejected: the web view lacks the tab configuration, and re-wiring delegates and observers onto a `BrowserTab` would duplicate `makeWebView`.
- Alternative: append the page to `tabs`, hidden, and remove it on dismiss. Rejected: every loop over `tabs` (save, sync, deck, ranks) would need to skip it, and a crash would restore it as a tab.

**The preview is the tab's web view.** The context menu's `previewProvider` creates the detached `BrowserTab` and returns a small controller showing its web view with the existing address strip. Tapping the preview pushes that same `BrowserTab` as a sheet page, so the page does not load twice. First task: measure the preview's time to first paint and memory against today's bare preview on a phone. If a full web view costs noticeably more (target: within 50 ms and 10 MB of today), the preview stays bare and the sheet page is made on tap, accepting one load on tap; the decision and numbers go into this file.

Measured 2026-12-15 on the iPhone Air (Debug, add-ons installed), 27 loads of five sites (Wikipedia, BBC, GitHub, Apple, The Verge) alternating bare and full web views:
- Main-thread creation: bare median 10.8 ms, full 13.5 ms (max 13.9).
- Load to finish: bare median 779 ms, full 422 ms; not slower with the full configuration.
- App-process memory after load: bare -4.5 MB, full +6.6 MB on average, with swings of +-20 MB per run; web content processes were not measured.
Decision: the preview is the tab's web view. Within the 50 ms target; the memory gap is inside the noise.

**Live page loops include sheet pages.** Ending camera and microphone capture on background, pausing private media, locking private tabs (closing private sheet pages) and the hidden-web-view cleanup iterate `tabs + sheetPages.map(\.tab)`. Camera and microphone are refused for sheet pages, as they are for glances today. Saving, sync and the deck see only `tabs`.

**Presentation.** One `LinkSheet` view presented from the root, recursively for the stack, as `GlanceView` is now. Detents `[.fraction(0.8), .large]`, `presentationContentInteraction(.scrolls)` so a scroll moves the page, not the sheet. Reaching `.large` triggers open-as-tab for the top page. Dismissal pops that page; dismissing the bottom one clears the stack.

**Header.** Drawn by the sheet, as `PageSheet` draws its own: the address capsule from the tab's committed address, a `Menu` labelled with the target's emoji or first letter (an inline `Picker` "Open in": This Tab for glances, then workspaces), and a `Button` with `arrow.up.right`. Without Zen workspaces, a glance's menu holds only This Tab and a link from another app shows no menu. Private glances show no menu, and the target is a new private tab.

**Links from other apps.** With `SettingsKey.openLinksInSheet` on (default true), `openLink` closes other sheets, clears `sheetPages`, and pushes one page with the `openLink` workspace rule as target. A second arriving link replaces that page and keeps a target the user picked. The share extension's `firbrowser://open` calls the tab path directly.

**History.** A regular sheet page records history on commit, as any tab does, so a dismissed page stays in history. Private pages record nothing.

**Found while implementing.**
- The menu always lists the page's starting target. Outside a Zen workspace it reads "New Tab", so without Zen a glance offers This Tab and New Tab.
- A page's request for a new window loads in the sheet, as glances did: `openPopup` would add a tab behind the sheet.
- A peek records no history; a glance records its visit when tapped if the page already finished loading.
- The preview lays the web view out with constraints; on release it goes back to frame layout, or the sheet and tab hosts showed it at 0x0.
- The tab's host adds a top inset the sheet lacks: open keeps the distance scrolled from the top.
- While the link sheet is up, the tab under it is not in front: no alerts, other-app prompts or camera prompts over another site's page. A camera call already running in it continues until Fir leaves the foreground (owner's choice, 2026-12-15; ending it when a sheet opens was rejected, since the page stays partly visible under the sheet).
- The HTTPS-Only fallback prompt follows the dialog rule, so a peek or a covered page never asks. A peek closing itself adds nothing to Recently Closed. Ending the private session closes private glances.
- At five glances a new one takes the fifth one's place, as before; the spec's "oldest gives way" was a wording slip.

## Risks / Trade-offs

- [Full web views for previews cost more per long press] -> Measured first, with a fallback that keeps today's preview.
- [Add-on content scripts run in previews that are only glanced at] -> Same as a background tab; add-ons already run on every regular page.
- [Pulling a sheet up by accident opens a tab] -> Content interaction scrolls the page; the tab is easy to close, and undo exists.
- [A live-page loop misses sheet pages and leaves media or capture running] -> One helper returning all live pages, used by those loops; `fir-security-reviewer` checks it.
- [Users used to Safari expect a tab from other apps] -> The switch in Settings > Tabs, and a What's New entry.

## Migration Plan

No stored data changes. `GlanceView`, `BrowserModel.Glance` and the interactive parts of `LinkPreviewController` are removed once the link sheet replaces them.
