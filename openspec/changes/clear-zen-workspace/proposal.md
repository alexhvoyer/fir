# Proposal

## Why

A TestFlight tester asked to get a Zen workspace back to a clean slate, as Zen on the desktop can: no open tabs, pinned tabs and essentials unloaded. Fir shows that state as the workspace's list of pinned tabs and folders, and the tester finds pinned tabs easier to reach there. Today the list never comes back once any tab is opened: Close All N Tabs always leaves one blank tab, so the workspace is never empty again.

## What Changes

- In a Zen workspace, **Close All N Tabs** now clears the workspace:
  - it closes every regular tab and leaves no blank tab;
  - the tabs tied to essentials and pinned-tab tiles close, so those tiles turn pale;
  - each opened Zen folder tab is unloaded back to its unopened card, as its Unload Tab does.
- After a clear, the workspace shows what it showed before any tab was opened: the pinned list, or for a workspace with folders the folder stacks.
- Picked from a page, the page closes into the deck on that workspace. No tab of the cleared workspace is in front or loaded.
- **BREAKING (behaviour):** in a Zen workspace, Close All no longer leaves a blank tab. This iPhone's own tabs and the Private workspace keep today's Close All, blank tab included.
- The tab count in the label counts only the tabs the action changes: unopened folder tabs are left out.
- The workspace title in the deck becomes a menu, with a chevron as a folder's name has, holding Close All N Tabs. A workspace can then be cleared without opening a page in it. The menu shows only when there is something to clear.
- Closed tabs go to Recently Closed. Close All has no Undo, as today.
- Zen does not change: closing never deletes a tab, pin or essential in Zen.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workspaces-and-zen-sync`: adds a requirement for clearing a Zen workspace with Close All, from the tabs-button menu and from the workspace title in the deck.

## Impact

- `Fir/BrowserModel.swift`: `closeAll(in:)` branches for Zen workspaces. It leaves no blank tab, resets folder tabs, and puts a tab from outside the workspace in front.
- `Fir/BrowserView.swift`: the tabs-button menu uses the new count, and the page closes into the deck after a clear.
- `Fir/SpacesViews.swift` / `Fir/TabSwitcherView.swift`: the workspace title in the deck header becomes a native `Menu` with a chevron.
- Strings: any new or changed labels need translations in `Fir/Localizable.xcstrings`.
- `docs/regression-checklist.md`: checks for the clear, from the page and from the deck, with and without folders.
- No change to sync, Zen records, saved sessions, private tabs or the address bar.
