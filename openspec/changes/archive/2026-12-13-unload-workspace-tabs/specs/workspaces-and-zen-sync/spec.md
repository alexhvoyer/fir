## ADDED Requirements

### Requirement: Unloading a workspace's other tabs
The tabs-button menu SHALL offer "Unload Other Tabs" while a tab of the workspace in front, other than the tab in front, holds a loaded page. It SHALL drop every such page from memory, leave the tab in front loaded, and keep each card with its place, picture, title and address. The Private workspace SHALL NOT offer it, and Zen SHALL NOT change.

Rejected: a long-press menu on the workspace switcher, because a menu on the switcher pill blocked its drags.

#### Scenario: Unload from the tabs button
- **WHEN** a workspace has five tabs with loaded pages and the user picks Unload Other Tabs in the tabs-button menu
- **THEN** the tab in front keeps its page
- **AND** the other four cards stay in the deck with their pictures and titles, their pages dropped from memory

#### Scenario: Nothing to unload
- **WHEN** every tab of the workspace except the one in front is already unloaded or was never opened
- **THEN** the tabs-button menu shows no Unload Other Tabs

#### Scenario: Private workspace
- **WHEN** the tab in front is private
- **THEN** the tabs-button menu shows no Unload Other Tabs

#### Scenario: Zen folder tab in the workspace
- **WHEN** an opened Zen folder tab is among the unloaded tabs
- **THEN** its card stays in its folder with the page it showed, and the folder in Zen is unchanged

### Requirement: An unloaded tab comes back as it was left
Opening a tab unloaded by Unload Other Tabs SHALL load its page again with the Back and Forward history it had, as long as Fir has not been relaunched since.

Rejected: reloading the page only, as a restored tab does, because the owner wants an unloaded tab to come back as it was left.

#### Scenario: Back after reloading
- **WHEN** the user opens a tab that was unloaded after visiting three pages in it
- **THEN** its last page loads again and Back leads to the two pages before it

#### Scenario: Address before the restored page commits
- **WHEN** an unloaded tab is opened and its page has not committed yet
- **THEN** the bar shows the address the tab had when it was unloaded, as a restored tab does
