# Design

## Menu

A SwiftUI `Menu("More", systemImage: "ellipsis")` with `.menuOrder(.fixed)`, the same glass circle and size as Settings and +. Items top to bottom:

1. Unload Other Tabs (`moon.zzz`): when the overview shows this iPhone's tabs (no device page), the workspace is not Private, and `unloadable(in: browser.space)` is not empty. In a workspace other than the open tab's, every loaded tab counts as "other"; the label stays, as the open tab is the one it spares.
2. Close All N Tabs (`xmark.square`, destructive): when there is no device page, Private is not locked, and `closable(in: browser.space)` is not empty. It calls the overview's existing `clear(_:)`, so the cards leave as from +.
3. A divider, then the folders as today, when the workspace has any.

The owner picked actions first and folders last, so the folders sit nearest the button the menu opens from.

## Visibility

The button shows when any of the three groups has an item. The flag is kept in `@State` and changed with `.spring(duration: 0.3)` on change, as the folders button did, so it scales and fades instead of popping. Hidden rather than disabled where empty (owner choice), so the switcher widens on another device's page.

The switcher shows its target at once but commits it when its spring stops, over a second later on a phone. The button, its counts and its actions follow the workspace on screen, and an action commits it first; otherwise Private kept the old workspace's button and offered to close its tabs.

## The closing menu's copy of its button

For about a second after a glass button's menu closes, UIKit still draws a copy of the button over the whole window (`_UIMorphAnimationContainerView`) and keeps the real one hidden. A page opened in that second had "..." over it, Private kept it over the switcher, and the deck had the tabs button's count over +. `LeavingMenu.hide()` shrinks the copy in place in 0.2 s when a page opens or More goes away, and hides it at once when a page closes to the deck: with a finger on the tabs button, its pressed glass flew across the screen while shrinking. The copy is found by class name; were it renamed, it would only stay its second again. Search needs no call: its keyboard and sheet cover the copy.

Rejected: hiding the menu's own container (the copy is not drawn there); hiding the copy at once as a page opens (the button blinked out before the page moved); alpha (the morph ignores it); a call on every page transition (a sideways swipe keeps the tabs button, which would blink).

## Card menu

SwiftUI's `contextMenu` fades the card it lifts, so the deck showed through it, and UIKit keeps the faded copy (`_UIReparentingView`) over the app for up to a second after the menu closes. Neither can be turned off.

`CardContextMenu` uses `UIContextMenuInteraction` instead, in the deck and the grid. The system lifts an empty view of the card's size, which sets the menu's layout. One opaque card, drawn between the menu's dimming and the menu, moves from the card's place to that view's place and back, while the card in the deck is hidden. The card is back in 0.35 s; the actions picked in the menu run then. A page opening, a deck drag, a grid scroll or a switcher drag ends the landing at once.

The menu's container and preview views are private and found by class name. Were they renamed, the menu would open over a card that stays in place; nothing else depends on them.

The items are UIKit's (`TabMenu.elements`), one list for the deck and the grid. VoiceOver and the other assistive technologies get them as actions of the card, as the interaction sits on an empty view.

## Duo

The camera column order becomes Settings, More, + (owner choice: the tab actions sit next to +).

## Alternatives

- A fifth button beside the folders button: squeezes the switcher on every workspace.
- Tab actions only in long-press menus (today): not discoverable.
- `ellipsis.circle`: a circle inside the glass circle.
- A second card image under SwiftUI's menu host: the owner saw two copies of the site (2026-12-23).
- Hiding the system's leftover copy by name: the fade itself stayed, only shorter.
- An opaque preview view for the system to lift: it fades any preview.
