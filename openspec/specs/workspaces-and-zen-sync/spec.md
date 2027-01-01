# workspaces-and-zen-sync Specification

## Purpose
Fir shows the user's Zen workspaces, folders, essentials and pinned tabs from the Mozilla account and lets them be changed from the phone, with the changes reaching Zen on the computer. Tabs of this iPhone that are not in any workspace get their own pins and folders, kept on the phone.

## Requirements

### Requirement: Zen folders as card stacks
Fir SHALL show each Zen folder as a stack of cards in its workspace's deck; tapping the stack expands it, and a chevron by the folder name opens its menu (Collapse or Expand, Unload Opened Tabs, Delete Folder). Fir alone keeps which folder is expanded: Zen syncs no collapsed state.

Rejected: a clear Menu over a self-drawn label to fix the chevron's late redraw, because the menu then closed into nothing. Only a fix that keeps the label as the menu's morph source is acceptable.

#### Scenario: Expand and collapse a folder
- **WHEN** the user taps a Zen folder's stack in the deck
- **THEN** the stack fans out into its cards
- **AND** choosing Collapse from the folder name's menu folds it back into a stack

#### Scenario: Folder card before and after opening
- **WHEN** a folder tab has not been opened in Fir
- **THEN** its card shows the site icon and title
- **AND** once it is opened, tapping the card again selects that same tab instead of opening a duplicate

### Requirement: Closing a Zen folder tab unloads it
Fir SHALL treat closing a Zen folder tab (swipe, page menu, tabs-button menu) as unloading it: the card stays in the folder, the page is dropped from memory, and Zen is not changed. Menus label this action "Unload Tab", offered in the card menu only once the tab has been opened.

Rejected: making close delete the tab in Zen, because everyday closing would silently empty the user's Zen folders.

#### Scenario: Swipe a folder card away
- **WHEN** the user closes an opened Zen folder tab
- **THEN** its card stays in the folder, unloaded
- **AND** the folder in Zen still holds the tab

### Requirement: Removing a tab from a Zen folder
Fir SHALL offer "Remove from Folder" for a Zen folder tab, which deletes its record in Zen (Zen closes it there) and keeps the page open in Fir as an ordinary tab. The card menu's "Close Tab" on a folder tab closes it in Fir and removes it from the Zen folder too; Undo puts it back in the folder with the name and address Zen had for it, unless the folder has been deleted since.

#### Scenario: Remove from Folder
- **WHEN** the user chooses Remove from Folder on a Zen folder tab
- **THEN** the tab leaves the folder in Fir and stays open as an ordinary tab
- **AND** the tab is removed from the folder in Zen after sync

#### Scenario: Remove fails
- **WHEN** the deletion does not reach the sync server
- **THEN** the tab goes back into the folder in Fir, so Fir and Zen agree

#### Scenario: Undo after following a link in a folder tab
- **WHEN** a folder's tab has gone on to another page, is closed with Close Tab and brought back with Undo
- **THEN** it is in the folder again, and the folder in Zen holds the address it held before, not the later page

### Requirement: Folder changes never rewrite existing folder records
Fir SHALL change Zen folders only by adding new records (a new folder together with its tabs in one batch, or a tab record that names its folder) and by sending deletions; it SHALL NOT rewrite an existing folder record. Any future rename or reorder of a folder must re-read the record and write it back only if unmodified since that read.

Rejected: uploading a folder record with Fir's copy of its tab list, because a stale list would overwrite changes made on the computer.

#### Scenario: Add a page to a Zen folder
- **WHEN** the user picks a folder under Add to Folder for a workspace tab
- **THEN** Fir uploads one new tab record pointing at that folder
- **AND** the page appears in that folder in Zen, and any Zen pin the page had moves into the folder

#### Scenario: New folder from a page
- **WHEN** the user creates a New Folder for a workspace tab
- **THEN** the folder and the page appear in Zen, with the page inside the folder
- **AND** the New Folder alert says the folder appears in Zen too

### Requirement: Folder tabs follow Zen
Fir SHALL keep one card per Zen folder tab: tabs Zen adds appear after sync, and tabs Zen drops are removed, except a tab already opened in Fir, which stays as an ordinary tab rather than take a page away. Deleting a Zen folder from Fir deletes the folder and its tabs in Zen; opened ones stay in Fir as ordinary tabs. An unopened card SHALL take Zen's new title and address. A tab detached from its folder SHALL forget its Zen record, so unpinning it changes nothing in Zen. Fir SHALL NOT pick an unopened folder tab by itself when another tab closes or Private is left.

#### Scenario: Folder deleted in Zen
- **WHEN** a folder with one opened and one unopened tab disappears from Zen
- **THEN** the unopened card goes away
- **AND** the opened tab stays in the workspace as an ordinary tab

### Requirement: Folders of this iPhone's tabs
Fir SHALL let this iPhone's own tabs (outside any Zen workspace) be grouped into folders that are never synced. Their menu offers Move to Workspace, which moves the tabs into a Zen workspace as one new Zen folder, and Ungroup. Closing a tab in such a folder closes it for real, unlike a Zen folder tab. When the move fails, the folder SHALL come back whole, pins included, and what Zen did take SHALL be deleted there.

#### Scenario: Move a local folder to a workspace
- **WHEN** the user chooses Move to Workspace on a local folder and picks a workspace
- **THEN** the folder and its tabs move into that workspace and appear in Zen as one folder
- **AND** if Zen does not take them, the folder and its tabs return to this iPhone's tabs as they were

#### Scenario: Close a tab in a local folder
- **WHEN** the user closes a tab in a local folder
- **THEN** the tab is closed, not unloaded, and a folder left empty goes away

### Requirement: Editing workspaces
Fir SHALL let the user create, rename (name and one emoji), reorder and delete Zen workspaces in Settings > Workspaces, also reached by touching and holding the deck's Settings button ("Edit Workspaces..."). Changes to existing records are written only if nobody changed them since Fir read them, retrying a few times; when a change cannot reach the sync server it is undone and Fir says so. An edit SHALL stay on screen over records read before it landed, and a failed one SHALL take back only itself.

Rejected: putting Edit Workspaces on the workspace switcher, because its long press drags the pill.

#### Scenario: Delete a workspace
- **WHEN** the user deletes a workspace in Settings > Workspaces
- **THEN** Fir asks for confirmation, saying Zen asks again on the computer and closes the workspace's tabs there
- **AND** the last remaining workspace offers no Delete

#### Scenario: Reorder keeps the computer's changes
- **WHEN** the user reorders workspaces while a workspace was added on the computer since the last sync
- **THEN** the new order is written without dropping that workspace or the essentials stored with the order

#### Scenario: New workspace before Zen lists it
- **WHEN** a workspace was just created on the phone
- **THEN** it appears after the workspaces Zen has ordered, until Zen places it

### Requirement: Pins of this iPhone's tabs
Fir SHALL keep pins of this iPhone's own tabs as a stored list that outlives the tab, each pin keeping the address it was pinned at. They show as a "Pinned" list on the start page and in the search sheet, with the same rows as a Zen workspace's; a tap goes to the pin's open tab or opens one for it, and touching and holding offers Unpin.

#### Scenario: Pin already open
- **WHEN** the user taps a pin whose tab is still open
- **THEN** Fir selects that tab instead of opening another

### Requirement: Closing a pinned tab removes its card
Fir SHALL remove the card of a closed pinned tab of this iPhone, since the pin stays reachable from the Pinned list; only Zen folder tabs unload on close.

Rejected: keeping the card and unloading it on close, and badged pin tiles among Essentials in the sheet; both were built and dropped by the owner.

#### Scenario: Close a pinned tab
- **WHEN** the user closes a pinned tab of this iPhone
- **THEN** its card goes away
- **AND** the pin stays in the Pinned list, and tapping it opens the pinned address in a new tab

### Requirement: Essentials belong to Zen
Fir SHALL offer Add to Essentials only when Zen workspaces are available; a tab of this iPhone adds to the default container's essentials. Fir keeps no essentials of its own, and pinning a workspace tab pins it in that workspace in Zen. Pinning and unpinning in Zen SHALL say they worked only once Zen has taken them, and a failure SHALL put the mark back. A pin or essential removed in Zen or from its tile SHALL take its tab's mark along, but only once Zen has taken the removal.

#### Scenario: Signed out
- **WHEN** the user is not signed in to sync
- **THEN** tab menus show Pin Tab but no Add to Essentials

#### Scenario: Unpin offline
- **WHEN** the user unpins a workspace tab without a connection
- **THEN** the tab keeps its pin mark and Fir says the action failed

### Requirement: Essentials and pinned tabs switch
Fir SHALL show one kind of tile at a time in a workspace's tile row. With both essentials and pinned tabs, a tile-tall star/pin switch starts the row, essentials by default; the choice is kept per workspace, and the switch scrolls with the tiles. With one kind there is no switch.

Rejected: one shared row (pins sat off-screen); a segmented Picker (not tile-tall, reset the choice at launch); a toggle, second row, pins first, deck stack, wrapping rows or title tap.

#### Scenario: Switch to pinned tabs
- **WHEN** the user taps the pin half of the switch in a workspace with essentials and pinned tabs
- **THEN** the row shows the pinned tabs instead of the essentials
- **AND** that workspace still shows pinned tabs after a relaunch, while other workspaces keep their own choice

#### Scenario: Wide screen
- **WHEN** the tiles stand in a column beside the deck on a wide screen
- **THEN** the switch is stacked vertically at the top of the column

### Requirement: Tiles tied to their tab
Fir SHALL tie a tab opened from an essential or pinned-tab tile to that tile: the tile is pale until a tab stands for it, and tapping it returns to that tab in any workspace. The tie survives relaunch and Recently Closed. Private tabs are never tied. While Zen has the tile, the tab's menus hide Pin Tab and Add to Essentials.

Rejected: clearing ties whenever Zen data is applied, because that can run with no Zen data at launch.

#### Scenario: Return to a tile's tab
- **WHEN** the user taps a pale essential, navigates elsewhere, goes back to the overview and taps the essential again
- **THEN** the same tab comes back and no new tab is added

#### Scenario: Private start page
- **WHEN** the user taps an essential on a private tab's start page
- **THEN** it opens in a private tab, not the ordinary tab tied to the tile

### Requirement: A tile's tab is an ordinary card
Fir SHALL show the tab tied to a tile as an ordinary card in the deck, closed like any other, which makes the tile pale again. A new tab opened from a pale tile grows out of the tile.

Rejected for now: Zen's tile-only tabs (no card, the page shrinking into the tile), postponed by the owner because it needs a new page-to-tile transition.

#### Scenario: Close a tile's tab
- **WHEN** the user closes the tab tied to an essential
- **THEN** its card goes away and the essential is pale again

### Requirement: A tile's tab keeps to its site
Fir SHALL open another site in a new tab of the same workspace when the user taps a link to it, or types its address, in a tab that an essential, a Zen pinned tab or a pin of this iPhone leads back to, so the tile always returns to its own site. Pages of the same site (same registrable domain) open in place. A link clicked by a script with no tap, and a page loaded by a script, stay in the tab, so a page cannot spawn tabs.

Without the Public Suffix List, hosts under a shared suffix such as github.io count as one site. A sign-in link to another site opens beside too, so the tied tab shows the result only after a reload. Once Zen no longer has the tile, its tab is ordinary again.

Rejected: untying the tab once it leaves the site, and loading the tile's address back into its tab on the next tap; the owner chose opening other sites beside the tab, as Arc does.

#### Scenario: Link to another site
- **WHEN** the user taps a link to x.com in the tab opened from the dtf.ru essential
- **THEN** x.com opens in a new tab in that workspace
- **AND** the essential still leads back to the tab on dtf.ru

#### Scenario: Same site
- **WHEN** the user taps a link to another dtf.ru page in that tab
- **THEN** it opens in the same tab

#### Scenario: Redirect off the site
- **WHEN** a tapped link to a dtf.ru page redirects to another site
- **THEN** that site opens in a new tab and the tied tab stays on its page

### Requirement: Tabs from another device
Fir SHALL open a tab picked from another device's list as an ordinary tab in the current workspace; closing its page shrinks it onto its card in that workspace, as in Safari.

Rejected: shrinking the page back into the device list row, because the owner did not want it.

#### Scenario: Open a device tab quickly
- **WHEN** the user swipes the switcher to another device's tabs and taps a tab before the switcher settles, then closes the page
- **THEN** the page shrinks onto its card in its workspace, not fading out over the device's list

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
Opening a tab unloaded by Unload Other Tabs SHALL load its page again with the Back and Forward history it had, also after Fir has been relaunched.

Rejected: reloading the page only, because the owner wants an unloaded tab to come back as it was left.

#### Scenario: Back after reloading
- **WHEN** the user opens a tab that was unloaded after visiting three pages in it
- **THEN** its last page loads again and Back leads to the two pages before it

#### Scenario: Address before the restored page commits
- **WHEN** an unloaded tab is opened and its page has not committed yet
- **THEN** the bar shows the address the tab had when it was unloaded, as a restored tab does

### Requirement: Choosing a default workspace
Settings > Workspaces SHALL offer a Default Workspace choice: None, or one of the Zen workspaces. The default SHALL be in effect only while Zen lists that workspace; otherwise Fir SHALL behave as with None and keep the choice. Zen SHALL never be told of the default.

#### Scenario: Pick a default
- **WHEN** the user picks a workspace as Default Workspace
- **THEN** it stands first in the workspace switcher, right after Private

#### Scenario: Default deleted in Zen
- **WHEN** the default workspace is deleted in Zen, or Zen Workspaces sync is turned off
- **THEN** Fir shows this iPhone's own tabs again and links open as with None
- **AND** if Zen lists the workspace again, it is the default again

### Requirement: The default workspace replaces this iPhone's tabs
While a default workspace is in effect, Fir SHALL show no section of this iPhone's own tabs. Every tab that would go among them SHALL go into the default workspace, and tabs already there SHALL move into it as ordinary cards. Tabs in local folders SHALL become loose cards. Local pins SHALL stay stored but not shown. Private tabs SHALL never move.

#### Scenario: Confirm the move
- **WHEN** the user picks a default while this iPhone has 5 open tabs of its own
- **THEN** Fir asks to move the 5 tabs into that workspace, and nothing changes if the user cancels

#### Scenario: Tabs moved in
- **WHEN** the user confirms
- **THEN** the 5 tabs appear as cards in the default workspace, in their order, and the "5 Tabs" item leaves the switcher

#### Scenario: Clear the default
- **WHEN** the user sets Default Workspace back to None
- **THEN** the moved tabs stay in the workspace, this iPhone's tabs section returns, and local pins show there again

### Requirement: Arrivals open in the default workspace
While a default workspace is in effect, links from other apps, Open in Fir from the share extension, searches from Spotlight and Shortcuts, and tabs sent from Zen SHALL open in the default workspace, whatever tab is in front.

#### Scenario: Another workspace in front
- **WHEN** a tab of another Zen workspace is in front and a link arrives from another app
- **THEN** the link opens in a new tab of the default workspace, in front

#### Scenario: Tabs sent from Zen
- **WHEN** three tabs are sent from Zen while a default is in effect
- **THEN** all three open in the default workspace, the last one in front
