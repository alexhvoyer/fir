## MODIFIED Requirements

### Requirement: Deck layout and gestures
Fir SHALL show a workspace's tabs as a deck of page-shaped cards: the focused card in front, later cards sliding in from the right over it, earlier cards tucked on the left. A Zen folder SHALL show as one stack that fans out into its cards when tapped. Swiping up and pulling down SHALL act on the card under the finger, any card on screen, not only the front one.

A swipe up SHALL let the user feel the point where letting go closes the card, by haptics alone (owner, 2026-12-19).

Rejected: the card hopping higher past that point, because the owner found the jump looked off (2026-12-19).

Rejected: closing only the front card on a swipe up, because the owner found it not native to have to bring a visible card to the front first (2026-12-19).

#### Scenario: Swiping through the deck
- **WHEN** the user swipes the deck sideways
- **THEN** the cards move with the finger and settle with one card in front

#### Scenario: Closing and opening a card by dragging
- **WHEN** the user swipes a card up, the front one or a neighbour showing at the side
- **THEN** that card leaves and its tab closes, and the front card stays in front; a folder's stack does not close this way
- **WHEN** the user pulls a card down
- **THEN** that card's tab opens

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

## ADDED Requirements

### Requirement: Long press on a card opens its menu
A long press on a tab card in the deck SHALL open the system context menu, lifting the card alone in its rounded shape as its preview, with the tab menu that the deck and grid share. Tab cards SHALL have no chevron or menu on their title. A folder stack SHALL keep the menu on its name. The menu SHALL NOT stop the deck's sideways swipe or the card's up and down drags: a drag that starts before the menu opens SHALL stay a drag.

Rejected: keeping the title menu next to the long press, because the owner chose one place for the menu as in Lens (2026-12-18).

#### Scenario: Touch and hold a card
- **WHEN** the user touches and holds the front card
- **THEN** the card lifts alone and the menu shows Pin, Bookmark and Share in a row above the other tab actions

#### Scenario: Swipe right after touching down
- **WHEN** the user touches a card and at once swipes the deck sideways
- **THEN** the deck moves with the finger and no menu opens

#### Scenario: Title
- **WHEN** the user taps a tab card's title
- **THEN** no menu opens; the tap opens the tab as a tap on the card does

### Requirement: Backdrop from the front card
Behind the card deck Fir SHALL show the front card's page, heavily blurred and dimmed (more in dark appearance), so the deck takes on the site's colours as Lens does, crossfading as another card comes to the front with no flash: the last picture stays under the next one until it has faded in. Without a picture, in Grid, on another device's page and in locked Private the plain material SHALL show.

Rejected for now: the workspace colour across the whole deck, parked by the owner on 2026-12-15 for fear of noise when switching spaces; the backdrop follows the site, not the workspace.

#### Scenario: Swiping to another card
- **WHEN** the user swipes from a dark purple page's card to a white page's card
- **THEN** the background crossfades from a dark purple tint to a neutral one, with no jump

### Requirement: Colours follow the workspace slide
A workspace's theme tint and Private's dark background SHALL be drawn behind all pages and crossfade with the switcher's slide, in light and dark appearance, instead of ending at a page's edge or switching when the slide settles. The selected workspace's pill SHALL be at most about three quarters of the switcher's width; a longer name SHALL end in an ellipsis.

Rejected: the tint drawn on each workspace's page, because it ended in a hard vertical edge mid-slide, and Private's colour scheme switching at the settle, because in light appearance its grey vanished at once (owner, 2026-12-19).

#### Scenario: Sliding from a workspace to Private
- **WHEN** the user drags the switcher slowly from a tinted workspace to Private
- **THEN** the tint fades and the background darkens in step with the finger, with no vertical edge

#### Scenario: Long workspace name
- **WHEN** the selected workspace is named "Default Workspace" on an iPhone 18 Pro
- **THEN** the pill stays inside the switcher's capsule and the name ends in an ellipsis

