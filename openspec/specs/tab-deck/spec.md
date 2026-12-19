# tab-deck Specification

## Purpose
The card deck is Fir's default tab overview: the page shrinks onto its card, cards are swiped through one at a time, and the page grows back out of a tapped card. It aims to feel like Safari's tab overview, and the workspace switcher in its bottom bar imitates Safari's tab-group lens.

## Requirements

### Requirement: Deck layout and gestures
Fir SHALL show a workspace's tabs as a deck of page-shaped cards: the focused card in front, later cards sliding in from the right over it, earlier cards tucked on the left. A Zen folder SHALL show as one stack that fans out into its cards when tapped.

A swipe up SHALL let the user feel the point where letting go closes the card, by haptics alone (owner, 2026-12-19).

Rejected: the card hopping higher past that point, because the owner found the jump looked off (2026-12-19).

#### Scenario: Swiping through the deck
- **WHEN** the user swipes the deck sideways
- **THEN** the cards move with the finger and settle with one card in front

#### Scenario: Closing and opening a card by dragging
- **WHEN** the user swipes the front card up
- **THEN** the card leaves and its tab closes; a folder's stack does not close this way
- **WHEN** the user pulls the front card down
- **THEN** its tab opens

#### Scenario: Feeling where a swipe up closes
- **WHEN** the user swipes a card up
- **THEN** small ticks are felt every few points the card travels, close together but not continuous
- **WHEN** the card passes the point where letting go closes it
- **THEN** a double pulse, as the system's success haptic, is felt and the ticks stop; the card itself keeps following the finger
- **WHEN** the user drags it back below that point
- **THEN** the ticks come back, and letting go keeps the tab

#### Scenario: Folder stack
- **WHEN** the user taps a Zen folder's stack
- **THEN** it fans out into its cards, and the folder's title menu collapses it again

### Requirement: Hand-built page-to-card transition
Fir SHALL animate between the page and its card with its own transition: a snapshot of the page, masked to the card's rounded shape and scaled onto the card's frame, driven by a spring tuned against Safari. Sheets (page menu, search, settings) SHALL keep the system zoom transition.

Rejected: presenting the page as a fullScreenCover with the system zoom navigation transition, because its duration, curve and dimming cannot be tuned (the close was slower than Safari), an opaque cover let the deck disappear behind a fast close, the moved web view showed blank on the device, and its interactive close only follows a pull down, not a swipe up on the bar.

#### Scenario: Opening and closing a card
- **WHEN** the user taps a card
- **THEN** the page grows out of that card to full screen
- **WHEN** the user closes the page to the overview
- **THEN** it shrinks back onto the same card

#### Scenario: Reduce Motion
- **WHEN** Reduce Motion is on and the user opens or leaves a page
- **THEN** the page switches without the card morph

### Requirement: Fresh card picture at every transition
Fir SHALL take a new snapshot of the page at the start of every page-to-deck transition, unless the tab already has a picture and is still loading, so the card never jumps to an outdated image when the transition ends. Fir SHALL also refresh the picture shortly after the page's scrolling goes idle and after a load finishes.

Rejected: refreshing only after touches, because a playing video changes the page with no touch at all; a periodic timer, because of heat. Do not skip the transition snapshot to save its cost.

#### Scenario: Page changed without outer scroll
- **WHEN** a page changed by scrolling an inner element, closing an in-page sheet or playing video, and the user goes to the deck
- **THEN** the card shows the page as it is now, not as it was at load

#### Scenario: Tab still loading
- **WHEN** a restored tab with a saved picture has not painted yet and the user goes to the deck
- **THEN** the card keeps the saved picture

### Requirement: Deck under the page follows the current layout
While a page covers the deck, Fir SHALL place the deck at the selected tab's slot read from the current layout, not at a stored scroll position, so the page always shrinks onto its own card.

Rejected: drawing the deck under the page from the stored position, because a sync that folds a Zen folder into a stack changes the layout first and the position one update later, and the card's measured frame stayed stale.

#### Scenario: Sync changes the layout under the page
- **WHEN** the user is signed in with a Zen folder in the workspace, launches Fir and taps the tabs button at once while the sync folds the folder into a stack
- **THEN** the page shrinks straight onto its card, without landing beside it first

### Requirement: Deck holds still while a page grows from a side card
When the user opens a card that is not in front, Fir SHALL keep the deck where it is while the page grows out of that card, and SHALL centre the deck on the selected card only once the page covers it.

#### Scenario: Tapping a side card
- **WHEN** the user taps a card beside the front one
- **THEN** the page grows out of that card and the front card does not snap aside first

### Requirement: Saved picture over a reloading tab
When a tab reloads after a launch or after its web content process ended, Fir SHALL show the tab's saved picture over it until the page has painted (shortly after the load finishes, at most about 4 seconds), then fade it out. The picture SHALL let touches through, and the user's first drag on the page SHALL remove it at once.

Rejected: treating the first content-size change after commit as painted, because the picture then faded into a page's grey loading skeleton with images popping in. Rejected: making the picture take touches.

#### Scenario: Scrolling during the reload
- **WHEN** the saved picture still covers a reloading page and the user starts to scroll
- **THEN** the picture goes away and the user sees the live page they are moving

#### Scenario: Passive reload
- **WHEN** the user does not touch the reloading page
- **THEN** the picture stays until the page has painted, then fades out without a white flash

### Requirement: Workspace switcher pill and lens
The workspace switcher in the overview's bottom bar SHALL show the selected workspace as a drawn capsule (a flat fill, not glass) with its title. While the user drags the switcher, the capsule SHALL rise into a lens that magnifies and bends, near its rim only, a solid-coloured copy of the labels passing under it; letting go SHALL ease the lens back down as the strip settles on the nearest workspace. The title and the lens copy SHALL swap without a crossfade.

Rejected: glass for the pill or lens in any form (clear glass over the bar showed an empty frosted pill on the device, because glass does not see another glass's content on hardware; a glass pill at rest showed dark fades at its ends; bar glass as a background left the labels faint). Rejected: colour fringes or smeared sampling in the lens shader, which read as doubled text. Rejected: wrapping the bottom bar in a GlassEffectContainer, which drew the pill under the glass.

#### Scenario: Dragging the switcher
- **WHEN** the user drags along the switcher
- **THEN** the pill grows into a lens with a lit rim, the labels under it are magnified without doubling, and the workspaces follow the finger

#### Scenario: Letting go
- **WHEN** the user lifts the finger
- **THEN** the lens eases down into the pill as the strip settles, with no jump and no doubled title

### Requirement: Cards mark tabs whose page is not in memory
A tab that has an address but no page in memory SHALL show a `moon.zzz` symbol after its title, on its card in the deck and on its cell in the grid. The symbol SHALL go once the tab holds its page again. A tab without an address SHALL NOT show it.

Rejected: marking only tabs unloaded by Unload Other Tabs or Unload Tab, because restored tabs reload when opened too, and the owner wants every such tab marked.

#### Scenario: After Unload Other Tabs
- **WHEN** the user picks Unload Other Tabs and opens the deck
- **THEN** every card except the one in front shows the moon after its title

#### Scenario: After a relaunch
- **WHEN** Fir relaunches with several tabs and the user opens the deck
- **THEN** every card except the tab in front shows the moon

#### Scenario: Opening a marked tab
- **WHEN** the user opens a card that shows the moon and returns to the deck
- **THEN** that card no longer shows it

#### Scenario: Blank tab
- **WHEN** a new tab has no address yet
- **THEN** its card shows no moon
