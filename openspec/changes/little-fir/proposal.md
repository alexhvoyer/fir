# Proposal

## Why

Every link tapped in another app becomes a new tab, so the deck fills with pages looked at once. Fir already has a page-in-a-sheet for links inside Fir (glances, opened by tapping a link preview), but it is a bare preview: no content blocking, add-ons or autofill, and keeping it as a tab loads it again. One link sheet for both entry points fixes the pile-up, as Arc's Little Arc does, and makes glances real pages.

## What Changes

- **One link sheet.** A page in a sheet that can become a tab, used by links from other apps and by glances. The sheet holds a full Fir page from the first load (blocking, add-ons, autofill, the address rules), and becoming a tab keeps the loaded page without a reload.
- **Header row.** A shortened address capsule, a round workspace button and an `arrow.up.right` button that opens the page as a tab. Pulling the sheet to the top does the same.
- **Workspace button.** Shows the target workspace's emoji, or its first letter without one. A plain tap opens an "Open in" menu with every workspace by full name, the target checked. For a glance the menu starts with This Tab, which loads the page in the tab it came from. Without Zen workspaces, the menu has only This Tab for a glance and the button is absent for a link from another app.
- **Links from other apps** open in the link sheet over the tab in front. Their default target is the default workspace, else the front tab's workspace, never private. A new arriving link replaces the sheet, and closes any glance stack. Swiping down discards the link; it stays in history.
- **Glances** keep stacking: a link previewed inside a glance opens a glance over it, up to five. A glance's default target is the workspace of the tab it came from.
- **Private.** A glance from a private tab stays private: no workspace button, and the arrow opens a private tab. A link from another app is never private.
- **BREAKING (behaviour):** glances lose their bottom bar (Open in New Tab, Open); both actions move to the header.
- A switch in Settings > Tabs, Open Links in a Sheet, on by default. Off sends links from other apps straight to a tab, as today. Glances are unaffected by the switch.
- Out of scope: the share extension's Open in Fir, which keeps opening a tab; per-workspace cookies (all regular workspaces share one website data store).

## Capabilities

### New Capabilities
- `link-sheet`: the sheet that shows a live page over the current one and can turn it into a tab: header, workspace target, stacking, private behaviour, dismissal.

### Modified Capabilities
- `system-integration`: links from other apps open in the link sheet first, with a switch to keep opening them as tabs.

## Impact

- `Fir/GlanceView.swift`, `BrowserModel.glances` and `LinkPreviewController` in `Fir/BrowserModel.swift` are replaced by the link sheet; `FirApp.swift` `onOpenURL` and `BrowserModel.openLink` route links into it.
- The long-press preview builds a full tab web view instead of a bare one: its cost is measured first (see design).
- `Fir/SettingsView.swift` (Tabs) gains the switch, with a new `SettingsKey`.
- Security: address after commit, app lock, private tabs, camera and microphone refusal for sheet pages. `fir-security-reviewer` runs on the implementation.
- System parts only: sheet with detents, `Menu`, toolbar buttons.
