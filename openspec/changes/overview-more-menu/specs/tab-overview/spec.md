## RENAMED Requirements

- FROM: `### Requirement: Folders button`
- TO: `### Requirement: More menu`

## MODIFIED Requirements

### Requirement: More menu
The overview SHALL show a More button (three dots on glass) beside Settings (right of it at the left of the bottom bar; between Settings and + in the Duo's camera column). Its menu SHALL list, top to bottom: Unload Other Tabs, when the workspace is not Private and has loaded tabs other than the open one; Close All with the number of tabs, when the workspace has tabs to close and Private is not locked; then the workspace's folders in deck order. Picking a folder SHALL open it and bring it into view: the deck centres its first card, and the grid scrolls the folder's name to the top. Close All SHALL behave as from the long-press menu of +. The button SHALL be absent where its menu would be empty (another device's tab page, locked Private, a workspace with nothing to unload, close or open), and SHALL scale and fade in and out rather than pop. Just after its menu closed, the button SHALL leave with the overview too: nothing of it stays over an opening page or over the switcher in Private.

Rejected: tapping the selected switcher pill, because nobody would discover or remember a tap on something that looks scroll-only. Rejected: a menu on the pill, because it took the touch and drags from the pill stopped switching. Rejected: a scroll-to-top button, because it helps only Grid and the top is not the named folder. Rejected: a fifth button for the tab actions, because it squeezes the switcher; and leaving them only in long-press menus, because nobody guesses those buttons can be held (owner, 2026-12-21). Rejected: `ellipsis.circle`, a circle inside the glass circle.

#### Scenario: Jumping to a folder
- **WHEN** the user picks a folder from the More menu
- **THEN** the deck fans that folder out and centres its first card, also when another folder was open

#### Scenario: Workspace without folders
- **WHEN** the user opens the More menu in a workspace with tabs and no folders
- **THEN** it offers Close All with the number of tabs, and Unload Other Tabs when other tabs are loaded

#### Scenario: Another device's tabs
- **WHEN** the user switches to another device's tab page
- **THEN** the More button scales and fades out

#### Scenario: Opening a page right after closing the menu
- **WHEN** the user closes the More menu and at once taps a card
- **THEN** the button shrinks away as the page grows, and nothing of it shows over the page

### Requirement: One bar of overview buttons
The overview SHALL have no top row of buttons and no workspace title: the workspace's name is on the switcher pill. Its buttons SHALL share the bottom bar, upright and on its side: Settings and More on the left, the switcher, and + on the right (on the Duo they stay in the camera column). Close All for the workspace SHALL be in the More menu, in the long-press menu of +, and in the tabs-button menu on a page.

Rejected: a title row with Settings and folders above the essentials, because with the bottom switcher it showed the workspace's name twice and made the overview look crowded (owner, 2026-12-19).

#### Scenario: Upright overview
- **WHEN** the user opens the overview of a Zen workspace on an upright iPhone
- **THEN** the essentials row is at the top, no title or top buttons show, and Settings, More, the switcher and + sit in the bottom bar

#### Scenario: Close All from +
- **WHEN** the user touches and holds + in the overview of a workspace with tabs to close
- **THEN** a menu offers Close All with the number of tabs

### Requirement: Grid cell press and context menu
A grid cell SHALL not change size under the finger; press feedback is left to the system. The context menu SHALL sit on the cell's picture only and lift the card alone, in its rounded shape, as one opaque object with no copy left behind, as in the deck.

Rejected: a press scale on the cell, because the system menu lifts a snapshot of the view's bounds and cut the grown cell. Rejected: padding the menu host, moving the scale outside the context menu (it broke the sideways swipe), a shadow lift instead of a scale, and a separate press gesture (it took every touch, so swipes never began). Rejected: the menu over card and title, which pulled the card's shadow into the lift as a grey box.

#### Scenario: Touch and hold a cell
- **WHEN** the user touches and holds a grid cell
- **THEN** the menu lifts the card alone in its rounded shape, nothing cut and no grey box around the title
