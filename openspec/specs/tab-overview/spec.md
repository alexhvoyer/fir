# tab-overview Specification

## Purpose
The tab overview shows a workspace's tabs either as the card deck or as a Safari-style grid, in the order the user picked. It also carries the folders button that jumps to a workspace's Zen folders, and adapts its layout on wide screens.

## Requirements

### Requirement: Overview layout setting
Fir SHALL offer two tab overview layouts, Cards and Grid, in Settings > Tabs > Tab Overview and during onboarding. Cards SHALL be the default. Deck and grid SHALL share the same tab and folder menus. The tab menu SHALL start with a row of icon actions, Pin or Unpin, Bookmark or Remove Bookmark, and Share, each shown only where it applies today (no bookmark for a private tab, no pin for a Zen folder tab or a tile's tab), followed by the rest of the tab actions.

#### Scenario: Picking Grid
- **WHEN** the user sets Tab Overview to Grid
- **THEN** the overview shows the workspace's tabs side by side in at least two columns, each cell a page picture with its title under it

#### Scenario: Same menu in deck and grid
- **WHEN** the user touches and holds a tab in the deck and then the same tab in the grid
- **THEN** both menus start with the same row of Pin, Bookmark and Share, followed by the same items

#### Scenario: Private tab
- **WHEN** the user touches and holds a private tab's card
- **THEN** the row has no Bookmark action

### Requirement: Page grows out of its grid cell
In Grid, Fir SHALL grow the page out of the tapped cell and shrink it back onto the selected tab's cell, through the same transition as the deck, with the grid's smaller corner radius. While the page grows, the grid SHALL not scroll; under the page it SHALL keep the selected cell in view so the page has a cell to land on.

#### Scenario: Opening an off-centre cell
- **WHEN** the selected cell is scrolled off centre and the user taps it
- **THEN** the grid stays still while the page grows out of the cell

#### Scenario: Closing the page
- **WHEN** the user goes back to the grid from a page
- **THEN** the page lands exactly on its cell, and the cell shows its picture

### Requirement: No selected-tab outline
Neither the deck nor the grid SHALL outline the selected tab: in the deck it is the card in front when the overview opens, and in the grid the cell the overview opens on.

Rejected by the owner: an accent ring around the selected grid cell, because the deck marked nothing and the two layouts disagreed.

#### Scenario: Opening the grid
- **WHEN** the user opens the grid from a page
- **THEN** the page lands on its cell and no cell has a coloured outline

### Requirement: Top buttons sit on a bar
The overview's top buttons (Settings, Folders) SHALL sit on a safe area bar, and the grid SHALL use the soft scroll edge effect at its top as at its bottom, so cells scrolling under the buttons fade instead of showing through their glass.

#### Scenario: Scrolling the grid up
- **WHEN** the user scrolls a long grid so cells pass under Settings, in light and dark appearance
- **THEN** the cells fade under the button and its gear stays legible

### Requirement: Grid draws every cell
Fir SHALL build the grid from plain rows that draw every cell, with one layout per section so a cell that moves to another row keeps its identity and slides there.

Rejected: LazyVGrid or LazyVStack, because their cells kept a page's picture hidden after the page closed. Rejected: one stack per row, because cells moving up a row popped instead of sliding.

#### Scenario: Cell moves up a row
- **WHEN** a tab closes and the cells after it reflow
- **THEN** each cell slides into its new place, from the start of a row to the end of the previous one

### Requirement: Grid cells redraw on their own
A grid cell SHALL be rebuilt only when its own tab, size, folder choices or state changes, not each time a page opens or closes. What a kept cell does on a tap SHALL read system settings live, such as Reduce Motion.

#### Scenario: Reduce Motion turned on with the grid open
- **WHEN** the user turns on Reduce Motion and then closes a cell by its button
- **THEN** the tab closes at once, without the cell flying off

### Requirement: Folders in the grid
A closed Zen folder SHALL show in the grid as one cell: its front tab with a pile behind it, and the folder name with its tab count. Tapping it SHALL open the folder into its own section headed by the folder's name, with its cards sliding out of the pile and the following cells moving to make room; collapsing SHALL slide them back. When the overview centres on the selected tab, that tab's folder SHALL be open, because a closed pile has no frame for its other tabs.

Rejected: an identity transition on the cells, because a folder whose section was inserted in a lower row faded in place instead of sliding.

#### Scenario: Opening a folder
- **WHEN** the user taps a closed folder's cell
- **THEN** its cards slide out of the pile into their places, no row fades, and the folder name's menu collapses it again

### Requirement: Swipe and button close in the grid
A grid cell SHALL follow a sideways swipe: to the left with the finger, closing the tab past a third of the cell's width or on a fast fling; to the right with growing resistance, never closing. A flick back to the right SHALL keep the tab however far the cell went. The close button SHALL send the cell off to the left the same way. The cell SHALL fly off first and the tab SHALL close on a timer afterwards; a cell revived by Undo during its removal SHALL return to its own place with a working close button. Under Reduce Motion the tab SHALL close at once.

Rejected: closing the tab in the fly-off animation's completion, because on the phone cells stayed off screen with the tab still open, and Undo revived a dead cell off screen. Rejected: closing at once with a per-cell removal transition, because the cell sometimes faded instead of sliding. Rejected: clearing the closing mark right after the close, because the leaving cell turned back mid-removal.

#### Scenario: Short swipe
- **WHEN** the user swipes a cell left less than a third of its width and lets go slowly
- **THEN** the cell springs back and the tab stays open

#### Scenario: Undo during removal
- **WHEN** the user closes a cell, by swipe or by button, and taps Undo while it is still leaving
- **THEN** the cell comes back in its own place and its close button works

#### Scenario: Dragging right
- **WHEN** the user drags a cell to the right
- **THEN** it follows with growing resistance and springs back without closing

### Requirement: Zen folder tabs in the grid
A cell for a tab from a Zen folder SHALL show an unload button (moon) instead of a close button, and only once that tab has been opened; unloading SHALL keep the cell. Closing such a tab SHALL be only in its context menu, because closing removes the tab from the folder in Zen.

#### Scenario: Unloading a folder tab
- **WHEN** the user taps the moon button on an opened Zen folder tab's cell
- **THEN** the tab unloads and its cell stays in the grid

### Requirement: Grid cell press and context menu
A grid cell SHALL not change size under the finger; press feedback is left to the system. The context menu SHALL sit on the cell's picture only and lift the card alone, in its rounded shape, as one opaque object with no copy left behind, as in the deck.

Rejected: a press scale on the cell, because the system menu lifts a snapshot of the view's bounds and cut the grown cell. Rejected: padding the menu host, moving the scale outside the context menu (it broke the sideways swipe), a shadow lift instead of a scale, and a separate press gesture (it took every touch, so swipes never began). Rejected: the menu over card and title, which pulled the card's shadow into the lift as a grey box.

#### Scenario: Touch and hold a cell
- **WHEN** the user touches and holds a grid cell
- **THEN** the menu lifts the card alone in its rounded shape, nothing cut and no grey box around the title

### Requirement: Grid workspace switch lands on the selected cell
When the user switches workspaces in Grid, a workspace sliding in that holds the selected tab SHALL arrive already scrolled to that tab's cell, and a workspace switched to SHALL open on its selected cell.

#### Scenario: Switching away and back
- **WHEN** a workspace has more tabs than fit, and the user swipes the bar to another workspace and back
- **THEN** the grid slides in already on the selected cell and stays put as the switch settles

#### Scenario: Opening a tab after a visit to another workspace
- **WHEN** the user drags the switcher to another workspace and back, then opens a tab and closes it
- **THEN** the page grows out of the tab's cell and shrinks back onto it, not from or to the side the cell slid off to

### Requirement: Order Tabs By
Fir SHALL offer Settings > Tabs > Order Tabs By with Opened (the default) and Recently Used. The setting SHALL apply to the overview only (deck, grid and the cards beside the page during a lift); swiping the address bar, key commands and the tab count SHALL keep the opened order. Folders SHALL lead in both orders. Recently Used SHALL put tabs oldest first, with the tab in use last, on the right, so cards slide in from the right over earlier ones.

Rejected: newest first. Do not switch the bar swipe to this order without the owner's decision.

#### Scenario: Recently Used
- **WHEN** Order Tabs By is Recently Used and the user opens A, B, C in order, then goes back to A
- **THEN** the overview shows B, C, A in both Cards and Grid, and swiping the bar still goes A, B, C

### Requirement: Recently Used order settles under the page
Fir SHALL take the Recently Used ranks only while the page covers the overview: when a transition ends with the page shown, when the selection changes without a transition, and at launch. Tabs opened since the last settle SHALL sort last. When the order or the setting changes, the deck SHALL re-centre on the selected card.

Rejected: sorting the overview live by last use or selection, because the grid reshuffled under a page growing out of a tapped cell.

#### Scenario: Tapping the last card
- **WHEN** Order Tabs By is Recently Used and the user taps a card or cell
- **THEN** the others stay still while the page grows, and back in the overview that tab is last

#### Scenario: Changing the setting from the overview
- **WHEN** the user switches Order Tabs By from the overview's Settings
- **THEN** the deck still shows the selected card in front

### Requirement: Closing from the overview
A tab closed from the overview SHALL select its neighbour in overview order. Closing the last regular tab of a workspace SHALL leave a new blank tab in that workspace and open it, as Safari does; Undo SHALL bring the closed tab back and drop the blank tab if it is still blank.

#### Scenario: Closing the selected last card
- **WHEN** Order Tabs By is Recently Used and the user closes the selected (last) card in the overview
- **THEN** the card before it is selected, not a neighbour in opened order

#### Scenario: Closing a workspace's only tab
- **WHEN** the user closes the only tab of a workspace from the overview
- **THEN** Fir goes on into a new tab in that same workspace, and Undo restores the closed tab and drops the blank one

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

### Requirement: Overview on wide screens
On a wide page (iPhone on its side, open Duo), a Zen workspace's essentials and pinned tabs SHALL stand in a column left of the deck or grid, inside the safe area, and the deck's tucked cards SHALL gather at the deck's left edge beside it.

Rejected: clipping or masking the deck at the column, because everything under the mask lost its vibrant secondary styling (folder heading icon, count, chevron). Rejected: letting the deck reach into the side safe areas on a wide page, because the centred cards jumped as a switch settled.

#### Scenario: iPhone on its side
- **WHEN** the user turns the iPhone on its side in a Zen workspace's overview
- **THEN** essentials and pinned tabs stand in a column on the left, the tucked cards stay right of it, and folder headings keep their icon, count and chevron

#### Scenario: Landscape shrink
- **WHEN** the user shrinks a page into its card on the Duo's inner screen or on an iPhone on its side, in Cards or Grid
- **THEN** no black strip shows below the page, and on the Duo the page lands on its card without a sideways jump and nothing draws over the camera column

### Requirement: One bar of overview buttons
The overview SHALL have no top row of buttons and no workspace title: the workspace's name is on the switcher pill. Its buttons SHALL share the bottom bar, upright and on its side: Settings and More on the left, the switcher, and + on the right (on the Duo they stay in the camera column). Close All for the workspace SHALL be in the More menu, in the long-press menu of +, and in the tabs-button menu on a page.

Rejected: a title row with Settings and folders above the essentials, because with the bottom switcher it showed the workspace's name twice and made the overview look crowded (owner, 2026-12-19).

#### Scenario: Upright overview
- **WHEN** the user opens the overview of a Zen workspace on an upright iPhone
- **THEN** the essentials row is at the top, no title or top buttons show, and Settings, More, the switcher and + sit in the bottom bar

#### Scenario: Close All from +
- **WHEN** the user touches and holds + in the overview of a workspace with tabs to close
- **THEN** a menu offers Close All with the number of tabs
