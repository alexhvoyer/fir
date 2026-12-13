# Spec Delta

## ADDED Requirements

### Requirement: Close All clears a Zen workspace
In a Zen workspace, Close All SHALL close every regular tab, tile tabs included, leave no blank tab, and unload each opened folder tab to its unopened card. The workspace SHALL then show its unopened state, with none of its tabs in front or loaded. Closed tabs SHALL go to Recently Closed and Zen SHALL NOT change. This iPhone's own tabs and Private SHALL keep a blank tab.

Rejected: a separate Unload Workspace item beside Close All, as two near-identical destructive items would confuse.

#### Scenario: Clear from a page
- **WHEN** a Zen workspace without folders has three open tabs, one of them opened from an essential, and the user picks Close All 3 Tabs in the tabs-button menu
- **THEN** the page closes into the deck on that workspace
- **AND** the deck shows the workspace's pinned list with no cards, and the essential is pale

#### Scenario: Workspace with folders
- **WHEN** a Zen workspace has a folder with two opened tabs and one regular tab, and the user picks Close All
- **THEN** the regular tab closes and both folder tabs are back to unopened cards in their folder, with no page loaded

#### Scenario: This iPhone's own tabs
- **WHEN** the user picks Close All among this iPhone's own tabs
- **THEN** every tab closes and one blank tab is left, as before

#### Scenario: Zen is unchanged
- **WHEN** a Zen workspace whose pinned tab was opened in Fir is cleared
- **THEN** the pinned tab is still pinned in Zen and its tile in Fir is pale

### Requirement: Clearing a workspace from the deck
The workspace title in the deck SHALL be a menu offering Close All while the workspace has a tab to close or an opened folder tab to unload. The Close All label, here and in the tabs-button menu, SHALL count only the tabs it changes.

Rejected: a long-press menu on the workspace switcher pill, because a menu there blocked its drags.

#### Scenario: Clear from the deck
- **WHEN** the deck shows a Zen workspace with open tabs and the user opens the menu on its title and picks Close All
- **THEN** the workspace is cleared as from a page, and the deck stays on it

#### Scenario: Nothing to clear
- **WHEN** a Zen workspace has no open tabs and no opened folder tabs
- **THEN** its title in the deck shows no menu

#### Scenario: Count leaves out unopened folder tabs
- **WHEN** a Zen workspace has two open tabs and a folder with three tabs never opened
- **THEN** the item reads Close All 2 Tabs
