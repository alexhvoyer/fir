# Design

## Context

Search is presented in three ways today:
- `BrowserView` presents `NewTabView` in a `.sheet(item: sheetSearch)`, which zooms from the address capsule for editing and recedes the screen with `ScreenRecess`.
- In Start Page style, `NewTabView(inline: true)` is a root overlay in the bar's place. With no sheet to present, the keyboard rises at once. On the simulator it opened in about 150 ms against about 590 ms for the sheet.
- Sheet dismissal does more than close: `onDismiss` hands over a pending Intelligence Search, and it calls `TileZoom.sheetGone()`.

Deck cards open their tab menu from the title (`TitleMenu` around `TabMenuItems`). The grid puts the same `TabMenuItems` in a `.contextMenu` on the cell picture. The deck drags with a `DragGesture(minimumDistance: 8)`.

Quick actions confirm in different ways. `PageSheet` swaps the Copy Link icon for a checkmark and plays a haptic. `LinkSheet` plays a haptic on Save Image. The tile and tab menus give no confirmation at all. The app lock lives in its own `UIWindow` at `.alert + 1`.

## Goals / Non-Goals

**Goals:**
- The search panel reuses `NewTabView`'s content and logic; only the container is new.
- One shared entry point for confirmations, so each new action needs a single call.

**Non-Goals:**
- Changing the search sheet on iPad or an iPhone on its side.
- Changing the order of the menu items below the new top row.
- A general toast system for errors or long messages.

## Decisions

### Panel: a third layout of `NewTabView`, presented like the inline bar

The `inline: Bool` flag becomes a layout with three values: sheet, bar and panel. The panel is a root overlay like `inlineSearchView`, so the keyboard comes up in the same pass with no presentation. It has three parts:
- a dim layer over the page, which closes the panel on a tap;
- a glass card above the field, scrolling the start page or the results;
- the field, pinned to the keyboard through the bottom safe area.

`searchIsInline` grows into one decision function that returns the layout for each mode, style and orientation. Like today, the page view takes that one value, so the overlay and the sheet never disagree.

Alternatives considered:
- A keyboard `inputAccessoryView` holding the field. Rejected: the content above the field would still need its own overlay, and a tall accessory view resizes the page's keyboard inset.
- A `.sheet` with a custom detent and no keyboard delay. Rejected: the sheet presentation itself is the measured cost.

### Close paths share one exit

The Intelligence Search hand-off and `TileZoom.sheetGone()` move out of the sheet's `onDismiss` into one function. Both the sheet dismissal and the panel's close call it, so neither path can skip a step.

### Panel drag

The panel takes a vertical drag. While the finger is down, the keyboard stays where it is, by the same rule the sheet drag follows. Past a threshold, or with a downward flick, the field loses focus and the panel goes down with the keyboard. Anything else springs the panel back. A drag down on the content does the same when every scroll view under the finger is at its top: a UIKit pan, recognized together with the list's, takes over and ends the list's own pan. The panel keeps one height; it does not grow on a pull up. The field and a thin top strip are `safeAreaBar`s over the content, so the system's soft scroll edge effect fades rows at both edges, as Lens does. At the top a gradient mask fades them out too: the blur alone left white cards cut sharp.

The page recedes as under the sheet, but not with `ScreenRecess`: that adds its snapshot on top of the root view, which would cover the panel. `PanelRecess` is a `UIViewRepresentable` under the panel's dimming, with the same Core Animation spring, and it follows the drag.

### Card menu: `.contextMenu` on the card picture, as in the grid

The deck card gets `.contextMenu` with `.contentShape(.contextMenuPreview, rounded rect)` on the picture only, following the grid lessons in the `tab-overview` spec. The top row is a `ControlGroup` of three buttons, which the system draws as an icon row; Share is a `ShareLink`. The same `TabMenuItems` view gains this row, so the deck and the grid stay identical. `TitleMenu` is removed from tab cards, and the folder name keeps `FolderMenu`.

Alternative considered: a `UIContextMenuInteraction` on a UIKit host. Rejected for now as more code, but it is the fallback if the SwiftUI menu takes the deck's drags (see Risks).

### Confirmation capsule: a pass-through window below the lock

SwiftUI has no system toast, so this is the one custom piece. It is a glass capsule with an SF Symbol and a short label, built from the system glass. A root overlay cannot work, because sheets cover it, and Copy Link is in the page menu sheet. So the capsule lives in its own `UIWindow` at level `.alert`, just below the lock's `.alert + 1`, with touches passed through. `ActionFeedback.show(_:)` takes a fixed set of cases (linkCopied, pinned, unpinned, bookmarked, unbookmarked, addedToEssentials, removedFromEssentials, imageSaved). Each case maps to a symbol, a localized label and a haptic, and the same label is posted as a VoiceOver announcement. Because the set of cases is closed, page text can never reach the capsule.

## Measurements

FrameMeter on the owner's iPhone Air, Debug build, 2026-12-19. Search Sheet style, upright, from a page. The sheet run forced the old sheet through a temporary launch switch on the same build. Each number is the main-thread stall summed over the 0.45 s after the tap (the keyboard included), median of 10-12 opens:

| Open from | Sheet (before) | Panel (after) |
|---|---|---|
| + | 191 ms (131-303) | 171 ms (143-208) |
| Address | 204 ms (200-223) | 166 ms (144-181) |
| Close, per search | 78 ms | 53 ms |

The panel removes about 20 ms from + and 40 ms from the address, and makes the open steadier (no 300 ms outlier). It does not remove the stall: most of what is left lands at the keyboard's appearance, which both paths pay.

Decision (owner, 2026-12-19, after these numbers): on an upright iPhone the panel replaces the sheet for Search Sheet style. Start Page style, the new tab as a tab of its own with search in the bar, stays supported alongside it. iPad and an iPhone on its side keep the sheet.

## Risks / Trade-offs

- [The deck's `.contextMenu` may delay or steal the sideways swipe and the up and down card drags.] Run the animation-check gestures (finish, call off, flick) on the simulator and the phone before anything else. If the menu takes drags, move to `UIContextMenuInteraction`.
- [The panel may still stall, because the keyboard costs about 70 ms of its own.] Measure with FrameMeter on the phone, sheet against panel on the same build, before removing the sheet path from upright iPhones. Report the numbers to the owner.
- [UI tests in `FirUITests` find search through the sheet.] Update their queries to the panel, and run the smoke suite on its own erased simulator.
- [Search Sheet style's setting name now describes a panel.] Keep the name for now; renaming it is the owner's call.
- [A capsule window at `.alert` may sit over system alerts the app presents.] Alerts are rare and the capsule lasts about 1.5 s. Accept it.
