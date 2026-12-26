# Proposal

## Why

Going from a page to the tab overview, the address bar only fades over the overview's bar in the same place. While the page is held part-way both show at once: the address over the workspace's name, the back arrow over the gear (owner's phone recording, 2026-12-26). The owner asked for a real morph and approved a drawn demo of it.

## What Changes

- On an upright iPhone the address bar turns into the overview's bar, and back, as one bar.
- Its glass follows the page: the capsule narrows into the workspace switcher and the More button splits off its left end like a drop. The back button's glass becomes Settings. With no back button, Settings splits off too.
- Its symbols and text do not follow the finger: they swap in about a quarter of a second where letting go starts to open the overview, so a held page never shows two sets, or none.
- The + stays still; the tabs count turns into +.
- Out of scope: bars at the top (iPad, iPhone on its side) and the Duo's camera column, where the two bars are not in the same place. They keep the fade.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `tab-deck`: adds how the page's bar turns into the overview's bar.

## Impact

- `Fir/BrowserView.swift`: the bar's layout takes the page's progress toward the deck.
- `Fir/TabSwitcherView.swift`: the overview's bar is hidden under a page and reports what it shows.
- `Fir/SpacesViews.swift`: a still copy of the switcher's labels and pill.
- `Fir/BarGlass.swift`: the glass shape with drops. Drawn by hand because the system's own merging needs a `GlassEffectContainer`, which the address capsule can't be in: its sheets then grew out of a black shape.
