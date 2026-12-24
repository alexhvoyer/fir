# Proposal

## Why

Unload Other Tabs and Close All are reachable only by touching and holding the bar's tabs button or the overview's +. The owner found that nobody would guess these buttons can be held. A fifth button in the overview's bottom bar would squeeze the workspace switcher, so the folders button becomes an always-visible "..." menu that holds the bulk actions as well as the folders (owner, 2026-12-21: "давай «...» вместо папок").

## What Changes

- The overview's folders button becomes a More button (three dots on glass), shown in every workspace where its menu has something, not only in workspaces with folders.
- Its menu lists Unload Other Tabs and Close All N Tabs first, then a divider and the workspace's folders, so the folders sit nearest the finger.
- Unload Other Tabs shows under the same conditions as in the tabs-button menu; Close All under the same conditions as in the long-press menu of +.
- The button is hidden where the menu would be empty: another device's tab page, locked Private, a workspace with nothing to close, unload or open.
- On the Duo's camera column the order becomes Settings, More, +.
- The long-press menus of the tabs button and + stay as shortcuts.
- The long-press menu of a card, in the deck and the grid, lifts one opaque card and leaves no copy behind; a side card in the deck opens none.
- Known cost: without folders the switcher is about one button narrower than before.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `tab-overview`: the folders button becomes the More menu; the bottom bar lists More in its place.
- `tab-deck`: the card menu opens from the front card only and leaves no copy of the card behind.
- `device-layouts`: the camera column holds Settings, More and +.

## Impact

- `Fir/TabSwitcherView.swift`: `foldersButton` becomes `moreButton`; the bottom bar and the Duo column order.
- `Fir/Localizable.xcstrings`: the "Folders" label goes out of use; "More", "Unload Other Tabs" and "Close All %lld Tabs" are already translated.
