# Proposal

## Why

After Unload Other Tabs, a relaunch, or an unloaded Zen folder tab, nothing on a card says whether opening it shows the page at once or loads it again. The owner asked for the moon symbol, which the unload actions already use, beside the title of such cards.

## What Changes

- A tab whose page is not in memory shows a small `moon.zzz` after its title: on its card in the deck and on its cell in the grid.
- "Not in memory" means the tab has an address but no web view: unloaded by Unload Other Tabs or Unload Tab, restored after a relaunch and not opened since, or a Zen folder tab never opened. A blank new tab shows no moon.
- The moon goes once the tab's web view exists, which is when it is opened.

## Capabilities

### New Capabilities

### Modified Capabilities

- `tab-deck`: cards mark tabs whose page is not in memory.

## Impact

- `Fir/BrowserModel.swift`: an observed flag for whether the tab holds a web view.
- `Fir/TabSwitcherView.swift`, `Fir/TabGrid.swift`: the symbol by the title.
