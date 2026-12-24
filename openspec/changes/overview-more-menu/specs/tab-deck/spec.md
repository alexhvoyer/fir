## MODIFIED Requirements

### Requirement: Long press on a card opens its menu
A long press on the front tab card in the deck SHALL open the system context menu, lifting the card alone in its rounded shape as its preview, with the tab menu that the deck and grid share. A side card SHALL open no menu on a hold, except with VoiceOver on, which cannot swipe the deck. From the hold until it lands the card SHALL be one opaque object: nothing shows through it, and no second copy of it stands at its old place. Once the menu closes, no copy of the card SHALL stay over a page that opens or a deck that moves; an action that moves or closes the card runs after the card has landed. Tab cards SHALL have no chevron or menu on their title. A folder stack SHALL keep the menu on its name. The menu SHALL NOT stop the deck's sideways swipe or the card's up and down drags: a drag that starts before the menu opens SHALL stay a drag.

Rejected: keeping the title menu next to the long press, because the owner chose one place for the menu (2026-12-18).

Rejected: the menu on side cards (the system lifts the card over its neighbours in one frame and drops it back as abruptly); SwiftUI's `contextMenu` (the system fades the card it lifts and leaves a copy behind for up to a second); a second card image under it (the owner saw two copies of the site, 2026-12-23).

#### Scenario: Touch and hold a side card
- **WHEN** the user touches and holds a card tucked at the side
- **THEN** no menu opens and the card stays under its neighbour

#### Scenario: Open the card right after its menu
- **WHEN** the user closes the menu and at once taps the card
- **THEN** the page grows out of the card with no copy of the card over it

#### Scenario: Touch and hold a card
- **WHEN** the user touches and holds the front card
- **THEN** the card lifts alone and the menu shows Pin, Bookmark and Share in a row above the other tab actions

#### Scenario: Lift and land
- **WHEN** the menu opens and closes
- **THEN** the card moves as one opaque picture, its old place empty while it is lifted, and the neighbour comes back over it as it lands

#### Scenario: Swipe right after touching down
- **WHEN** the user touches a card and at once swipes the deck sideways
- **THEN** the deck moves with the finger and no menu opens

#### Scenario: Title
- **WHEN** the user taps a tab card's title
- **THEN** no menu opens; the tap opens the tab as a tap on the card does
