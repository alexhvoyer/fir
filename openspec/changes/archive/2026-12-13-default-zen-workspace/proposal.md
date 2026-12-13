# Proposal

## Why

A TestFlight tester asked on 2026-11-30: "Let you set a specific profile as the default profile on the phone app (this way that's the main profile everything on your phone opens up and is the first one in the app, can get rid of the current tabs section that would be the default phone space." Today Fir always keeps a separate section of this iPhone's own tabs ("N Tabs") next to the Zen workspaces. Links from other apps open in the workspace of the tab in front, or among this iPhone's tabs when a private tab is in front. Someone who lives in one Zen workspace has no way to make it the phone's home.

## What Changes

- Settings > Workspaces gains a **Default Workspace** picker: None (today's behaviour) or one of the Zen workspaces.
- While a default is in effect, everything that arrives from outside the page opens in it, whatever tab is in front, Private included:
  - links from other apps;
  - the Share extension's Open in Fir;
  - searches from Spotlight and Shortcuts;
  - tabs sent from Zen.
- The default stands first in the workspace switcher, right after Private.
- The "N Tabs" section of this iPhone's own tabs is hidden while a default is in effect. Its tabs move into the default workspace as ordinary cards:
  - tabs in local folders become loose cards, and the emptied folders go;
  - local pins stay stored but are not shown, and come back when the default is cleared.
- Anything else that would have made a tab among this iPhone's own tabs makes it in the default instead.
- Picking a default when this iPhone has open tabs first asks to confirm moving them, with the count. The move is one-way: clearing the default later does not move them back.
- The default is in effect only while Zen lists that workspace. If it is deleted in Zen, Zen Workspaces sync is turned off or the user signs out, Fir behaves as with None until the workspace is listed again. The choice is kept.
- **BREAKING (behaviour), only for users who pick a default:** a link arriving while another workspace's tab is in front no longer opens in that workspace.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workspaces-and-zen-sync`: adds requirements for choosing a default workspace, moving this iPhone's tabs into it, and its place in the switcher.
- `system-integration`: "Fir as the default browser" changes where an arriving link opens when a default workspace is set.

## Impact

- `Fir/BrowserModel.swift`: a stored default workspace, in effect only while Zen lists it. It is used wherever a tab now goes among this iPhone's own tabs (`openLink`, Zen-sent tabs, add-on tabs, leaving Private, the Close All fallback). The move of this iPhone's tabs runs when the default comes into effect.
- `Fir/FirApp.swift`: tabs sent from Zen open in the default.
- `Fir/SpacesViews.swift`: a native `Picker` and a confirmation in `WorkspacesSettingsView`.
- `Fir/TabSwitcherView.swift`: switcher order, and no "N Tabs" item while a default is in effect.
- Strings: new labels and footer need translations in `Fir/Localizable.xcstrings`.
- `docs/regression-checklist.md`: checks for picking a default, a link from another app with Private in front, and the hidden section.
- No change to sync records: Zen never learns the default, and the move writes nothing to Zen. Private tabs stay private: nothing from a private tab moves anywhere.
