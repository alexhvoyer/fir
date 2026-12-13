# Proposal

## Why

A TestFlight tester asked for a way to unload a whole workspace, as Zen on the desktop can. Today Fir can only unload one Zen folder tab at a time. A workspace's other tabs keep their pages in memory until iOS reclaims them, and the only bulk action is Close All, which throws the tabs away.

## What Changes

- Add **Unload Other Tabs** (moon symbol) to the tabs-button menu, beside Close All N Tabs. It acts on the workspace in front.
- Every tab of that workspace except the one in front drops its page from memory. Each card stays where it is, with its picture, title and address.
- Opening an unloaded tab loads its page again and brings back its Back and Forward history, held in memory since the unload. After an app relaunch it loads like any restored tab, with no history, as today.
- The menu item shows only when at least one other tab in the workspace holds a loaded page.
- The item is not offered in the Private workspace.
- The single-tab Unload Tab of a Zen folder tab is unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workspaces-and-zen-sync`: adds a requirement for unloading a workspace's other tabs.

## Impact

- `Fir/BrowserModel.swift`: `BrowserTab` learns to drop its web view and rebuild it later from the saved history. `BrowserModel` gets an unload action for one workspace.
- `Fir/BrowserView.swift`: the new item in the tabs-button menu.
- Strings: "Unload Other Tabs" needs translations in `Fir/Localizable.xcstrings`.
- `docs/regression-checklist.md`: a check for the action.
- Restoring a page from saved history still shows an address only after commit, so the security-and-privacy rule for the address bar holds.
- No change to sync, to Zen records or to saved sessions.
