## MODIFIED Requirements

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

### Requirement: Folders button
In a workspace with folders, the overview SHALL show a folders button beside Settings (right of it at the left of the bottom bar, above it in the Duo's camera column). Its menu SHALL list the workspace's folders in deck order. Picking one SHALL open that folder and bring it into view: the deck centres its first card, and the grid scrolls the folder's name to the top. The button SHALL be absent in a workspace without folders, on another device's tab page and in locked Private, and SHALL scale and fade in and out rather than pop.

Rejected: tapping the selected switcher pill, because nobody would discover or remember a tap on something that looks scroll-only. Rejected: a menu on the pill, because it took the touch and drags from the pill stopped switching. Rejected: a scroll-to-top button, because it helps only Grid and the top is not the named folder.

#### Scenario: Jumping to a folder
- **WHEN** the user picks a folder from the folders button
- **THEN** the deck fans that folder out and centres its first card, also when another folder was open

#### Scenario: Workspace without folders
- **WHEN** the user switches from a workspace with folders to one without
- **THEN** the folders button scales and fades out

### Requirement: Overview on wide screens
On a wide page (iPhone on its side, open Duo), a Zen workspace's essentials and pinned tabs SHALL stand in a column left of the deck or grid, inside the safe area, and the deck's tucked cards SHALL gather at the deck's left edge beside it.

Rejected: clipping or masking the deck at the column, because everything under the mask lost its vibrant secondary styling (folder heading icon, count, chevron). Rejected: letting the deck reach into the side safe areas on a wide page, because the centred cards jumped as a switch settled.

#### Scenario: iPhone on its side
- **WHEN** the user turns the iPhone on its side in a Zen workspace's overview
- **THEN** essentials and pinned tabs stand in a column on the left, the tucked cards stay right of it, and folder headings keep their icon, count and chevron

#### Scenario: Landscape shrink
- **WHEN** the user shrinks a page into its card on the Duo's inner screen or on an iPhone on its side, in Cards or Grid
- **THEN** no black strip shows below the page, and on the Duo the page lands on its card without a sideways jump and nothing draws over the camera column

## ADDED Requirements

### Requirement: One bar of overview buttons
The overview SHALL have no top row of buttons and no workspace title, as in Lens: the workspace's name is on the switcher pill. Its buttons SHALL share the bottom bar, upright and on its side: Settings and the folders button on the left, the switcher, and + on the right (on the Duo they stay in the camera column). Close All for the workspace SHALL be in the long-press menu of +, as well as in the tabs-button menu on a page.

Rejected: a title row with Settings and folders above the essentials, because with the bottom switcher it showed the workspace's name twice and made the overview look crowded (owner, 2026-12-19).

#### Scenario: Upright overview
- **WHEN** the user opens the overview of a Zen workspace on an upright iPhone
- **THEN** the essentials row is at the top, no title or top buttons show, and Settings, the folders button, the switcher and + sit in the bottom bar

#### Scenario: Close All from +
- **WHEN** the user touches and holds + in the overview of a workspace with tabs to close
- **THEN** a menu offers Close All with the number of tabs
