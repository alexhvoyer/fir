# Design

## Context

- `BrowserModel.closeAll(in:)` calls `close(_:)` for every tab of the workspace and then clears Undo. `close(_:)` keeps one regular tab per workspace, as Safari's tab groups do. Closing the last one adds a blank placeholder, so after Close All the workspace always has a card.
- For a Zen folder tab, `close(_:)` swaps in a fresh unopened tab with the same id (`unload(_:to:url:inPlace:)`), so folder cards stay. A never-opened folder tab (`wasOpened == false`) is already in that state.
- `TabSwitcherView` draws `ZenSpacePage` (title, essentials, pinned list) for a Zen workspace whose `overviewTabs` is empty. On wide screens it draws `ZenSpaceSections` beside the pins column. A workspace with Zen folders always has folder tabs, so it shows folder stacks instead. That is its unopened state, and the clear keeps it.
- Tiles light up when `tab(forTile:)` finds a tab. Closing the tied tab turns the tile pale; nothing else is needed.
- The tabs-button menu (`BrowserView`, around the Unload Other Tabs item) shows Close All when `tabs(in:).count > 1`. That count includes unopened folder tabs.
- The deck header title is a plain `Text` (`ZenSpaceTitle`). Folder names in the deck are already a `Menu` with a chevron (`FolderLabel`), which is the pattern to follow.

## Goals / Non-Goals

**Goals:**
- In a Zen workspace, leave no open or loaded tab after Close All, so the deck shows the workspace's unopened state.
- Offer the same action from the deck, so a workspace can be cleared without opening a page in it.

**Non-Goals:**
- Changing single-tab Close, the Safari-style blank tab after closing a workspace's last tab, or Undo.
- Changing Close All for this iPhone's own tabs or the Private workspace.
- Any write to Zen.

## Decisions

- **Clear inside `closeAll(in:)`, branching on a Zen workspace.** Close regular tabs without the placeholder, and reset opened folder tabs through the existing folder unload. A separate `clear` path that duplicated `close` was rejected: Recently Closed, `detach`, snapshot deletion and private-session cleanup would drift apart. The likely shape is a flag on `close` that skips the placeholder and the neighbour selection, used only by the clear.
- **What is in front afterwards.** The last non-private tab outside the workspace in `tabs` order is selected. If there is none, a blank tab is added among this iPhone's own tabs and selected. `browser.space` stays on the cleared workspace, so the deck keeps showing it. Selecting a folder tab of the cleared workspace was rejected: selection loads it, which defeats the clear.
- **The count.** It counts regular tabs plus opened folder tabs (`wasOpened`), for the label, for the page menu's `> 1` rule and for showing the deck menu. A shared helper on `BrowserModel` serves the page menu and the deck menu. Today's count, which included unopened folder tabs, overstated what Close All does.
- **From a page: close the page first, then clear.** The page shrinks onto its own card as on any close. The clear runs when the deck is showing, and the cards leave with the deck's usual removal animation. Clearing first left the page with no card to land on (`fallbackCard`), which reads as a glitch. This needs a hook in `BrowserView`: a request on `BrowserModel` that `BrowserView` handles, as `tabSwitch` is handled.
- **Deck menu on the title.** `ZenSpaceTitle` becomes a native `Menu` whose label is the icon, the name and a `chevron.down`, as `FolderLabel` draws them. It holds one destructive item, "Close All N Tabs". Without anything to clear, the title stays plain text with no chevron. This is a system component, so no custom drawing is needed.
- **No confirmation dialog**, as today's Close All has none. Recently Closed keeps every closed tab.

## Risks / Trade-offs

- [Users who relied on Close All leaving a blank tab in a Zen workspace] → After the clear, + in the deck opens a new tab in that workspace as before. Single Close still leaves a blank tab.
- [Selecting a tab from another workspace could move the deck] → `close(_:)` sets `space` to the next tab's workspace when the workspace empties. The clear must not do that, and a check on the regression list covers it.
- [Media or camera in a closed tab] → `close(_:)` detaches every tab. The check for capture ending out of sight applies as for any close.
- [Wide layouts (iPad, iPhone Duo) draw the title in another row] → Check the title menu in both, and on the empty `ZenSpacePage` (which has no menu).

## Migration Plan

No data migration. Saved sessions are unchanged. Rollback is reverting the commit.
