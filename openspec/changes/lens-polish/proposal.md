# Proposal

## Why

Next to the Lens browser, Fir feels slower and less consistent. On the phone, opening search stalls the main thread for 110-250 ms, and earlier attempts showed the system sheet and keyboard cause it: prewarming the keyboard and a lazy results list did not help. Quick actions like Copy Link or Pin also behave differently from place to place: some confirm, some stay silent. Card actions hide behind a small chevron by the title. The owner compared the two apps on 2026-12-18 and picked these three fixes first.

## What Changes

- **BREAKING (behaviour):** On an upright iPhone, Search Sheet style no longer uses a sheet. A search panel rises with the keyboard: the field sits right above the keyboard, with the same content the sheet shows today above it. The page still recedes behind it, and a drag down closes it as on a sheet; it keeps one height and scrolls. iPad and an iPhone on its side keep the sheet, and Start Page style keeps editing in the bar. The two styles stay distinct.
- A long press on a tab card in the deck opens the system context menu with the card as its preview. A top row holds Pin, Bookmark and Share, and below it come the items the title menu shows today. The chevron and the title menu on tab cards go away. A folder's name keeps its own menu. The grid's cell menu gets the same top row.
- Quick actions confirm the same way everywhere: Copy Link, Pin and Unpin, Add Bookmark and Remove Bookmark, Add to Essentials, and Save Image. A short capsule shows under the Dynamic Island ("Link Copied", "Pinned") together with a haptic, and VoiceOver announces it.
- Not in this change: the bottom bar layout (a separate decision for the owner), and a Safari-style lift of the pressed link (rejected 2026-12-18).

## Capabilities

### New Capabilities
- `action-feedback`: how Fir confirms quick actions (capsule, haptic, VoiceOver announcement), where the capsule sits, and what it may show.

### Modified Capabilities
- `search-and-new-tab`: Search Sheet style becomes a keyboard panel on an upright iPhone. The sheet drag and the zoom out of the bar's glass now apply only where the sheet stays; the panel recedes the page too.
- `tab-deck`: tab cards get a long-press context menu, and the title menu is removed.
- `tab-overview`: the shared tab menu gets the top action row in the deck and the grid alike.

## Impact

- `Fir/NewTabView.swift`: the panel layout next to the existing sheet and inline-bar layouts.
- `Fir/BrowserView.swift`: how search is presented (`sheetSearch`, `inlineSearch`, `ScreenRecess` use), the Intelligence Search hand-off and `TileZoom.sheetGone` that today run on sheet dismissal, and swipe-to-new-tab.
- `Fir/TabSwitcherView.swift`: `TabCard`, `TitleMenu` and `TabMenuItems`.
- `Fir/TabGrid.swift`: the cell context menu.
- `PageSheet`, `LinkSheet`, `StartPage`, `BookmarksView` and the tile context menus: their quick actions call the shared confirmation.
- UI tests in `FirUITests` that open search through the sheet, and `docs/regression-checklist.md`.
- Security: the capsule shows fixed text only, never page data, and stays under the lock. The search panel keeps the private-tab and lock rules the sheet has.
