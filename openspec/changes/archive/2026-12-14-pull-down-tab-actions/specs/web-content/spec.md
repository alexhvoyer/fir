# Spec Delta

## ADDED Requirements

### Requirement: Pull-down actions on a page
Pulling a page down from its top SHALL move the whole page down, fixed headers included, and reveal a row of three actions in the strip it opens above the page, left to right: New Tab, Reload and Close Tab. Moving the finger sideways while the page is pulled SHALL pick an action; a straight pull picks Reload. Letting go past the pull threshold SHALL perform the picked action; nothing SHALL happen earlier.

#### Scenario: Straight pull reloads
- **WHEN** the user pulls the page down past the threshold and lets go without moving sideways
- **THEN** the Reload button pops, its arrow turns once, the page reloads and starts to return within half a second

#### Scenario: New Tab leaves no row behind
- **WHEN** the user picks New Tab and lets go
- **THEN** the New Tab button pops, the page returns and the row leaves before the new tab shows

#### Scenario: Closed page flies up
- **WHEN** the user picks Close Tab and lets go
- **THEN** the neighbour shows at once and the closed page flies up and fades, as a card swiped up in the tab overview

#### Scenario: Pull called off
- **WHEN** the user pulls the page down, then pushes it back up before the threshold and lets go
- **THEN** nothing happens and the page is as it was

#### Scenario: Pick changes
- **WHEN** the finger moves from Reload to Close Tab and back while the page is pulled
- **THEN** the pick moves with the finger, with one haptic tick per change unless Haptics is off

#### Scenario: The row shows when letting go will act
- **WHEN** the user pulls the page down past the threshold
- **THEN** a glass capsule appears under the picked button, with one firmer haptic tap unless Haptics is off; before the threshold the pick is only a bolder symbol, and pushing the page back above the threshold takes the capsule away

#### Scenario: Scrolling to the top is not a pull
- **WHEN** a flick ends in the top bounce with no finger on the page
- **THEN** no row appears and no action runs

### Requirement: Pull-down actions match the bar and menu
New Tab and Close Tab picked by a pull SHALL do what the bar's New Tab button and the tabs menu's Close Tab do, including the private-tab and default-workspace rules. On a Zen folder's tab the third action SHALL show Unload Tab and unload it, as the menu does.

#### Scenario: New tab by pulling left
- **WHEN** the user pulls the page down, moves the finger left until New Tab grows and lets go
- **THEN** a new tab opens exactly as from the bar's New Tab button

#### Scenario: Close tab by pulling right
- **WHEN** the user pulls the page down, moves the finger right until Close Tab grows and lets go
- **THEN** the tab closes as from the tabs menu, and its neighbour shows

#### Scenario: Private page
- **WHEN** the user picks New Tab on a private page
- **THEN** a private tab opens, as from the bar's New Tab button there

#### Scenario: Zen folder tab
- **WHEN** the user pulls a Zen folder's tab down and picks the third action
- **THEN** the action shows Unload Tab and the tab unloads, its card staying in the folder

### Requirement: Pull-Down Actions setting
Settings > Tabs SHALL offer a Pull-Down Actions switch, on by default. With it off, a pull SHALL only reload, with the system pull-to-refresh spinner. Changing it SHALL apply to open tabs at once.

#### Scenario: Turned off
- **WHEN** the user turns Pull-Down Actions off and pulls a page down
- **THEN** the system spinner appears and the page reloads, with no row
