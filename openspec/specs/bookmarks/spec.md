# bookmarks Specification

## Purpose
Fir saves bookmarks and shares them with Zen and Firefox through the Mozilla account. Recent bookmarks sit on the start page, matches show in search, and the full folder tree opens from the start page.

## Requirements

### Requirement: Bookmarks shared through sync
Fir SHALL keep bookmarks in the same local store as history and sync them with the account's bookmarks engine, switchable in Settings > Sync > Bookmarks (on by default). Only http and https bookmarks are shown or opened, since synced bookmarks can hold bookmarklets and queries.

#### Scenario: Bookmarks from Zen
- **WHEN** the user signs in and a sync completes
- **THEN** Zen's bookmarks appear under Bookmarks Toolbar, Bookmarks Menu and Other Bookmarks in the full list
- **AND** a javascript: bookmark from Zen is not listed

### Requirement: New bookmarks go to the Mobile folder
Fir SHALL add new bookmarks to the Mobile Bookmarks folder, as Firefox for iOS does. The start page shows the newest ten bookmarks of that folder in a Bookmarks section, which can be switched off in Settings > Tabs > On the Start Page and from the start page's Edit, both kept in step.

#### Scenario: Bookmark appears on the start page and in Zen
- **WHEN** the user bookmarks a page in Fir
- **THEN** it shows in the start page's Bookmarks grid
- **AND** after sync it shows in Zen's Mobile Bookmarks

### Requirement: Full bookmark list from the start page only
Fir SHALL open the full bookmark list (folders, search across them) only from "Show All" in the start page's Bookmarks header, as a sheet; a bookmark picked there opens where the start page would open it. With the Bookmarks section hidden or the Mobile folder empty, the full list cannot be reached; this gap is accepted.

Rejected: a Bookmarks entry in Settings (removed by the owner) and an entry in the page menu (turned down).

#### Scenario: Open a bookmark from Show All
- **WHEN** the user taps Show All on the start page and picks a bookmark in a Zen folder
- **THEN** the sheet closes and the bookmark loads where a start page pick would

### Requirement: Bookmark toggle in the page sheet
Fir SHALL put the bookmark toggle as an icon in the page sheet's address capsule: it fills when the page is bookmarked, and a second tap removes the bookmark.

Rejected: a fifth tile in the page sheet's action row, because on narrow screens it broke tile titles over two lines.

#### Scenario: Toggle a bookmark
- **WHEN** the user taps the bookmark icon in the page sheet
- **THEN** the icon fills
- **AND** tapping it again empties it and removes every bookmark of that address

### Requirement: Bookmark actions on cards and in search
Fir SHALL offer Save or Unsave in the top row of a tab card's menu, and list matching bookmarks in search as the user types, labelled "Bookmarks" beside the host.

#### Scenario: Search finds a bookmark
- **WHEN** the user types part of a bookmarked page's title in search
- **THEN** the bookmark is listed with "Bookmarks" beside its host

#### Scenario: Save from a card
- **WHEN** the user long-presses a regular tab's card and taps Save
- **THEN** the page is bookmarked and the confirmation capsule says Bookmark Added

### Requirement: No bookmarks from private tabs
Fir MUST NOT offer a bookmark action for a private tab, because private browsing leaves nothing on disk. Changing this needs the owner's decision.

#### Scenario: Private tab
- **WHEN** a private tab is in front
- **THEN** neither the page sheet nor the card menu offers to bookmark it

### Requirement: Sign-out never wipes bookmarks during a sync
On sign-out Fir MUST wait for a running sync to finish, then wipe local bookmarks, history and passwords, then disconnect sync; the account and Zen keep their bookmarks. This holds also when the wipe finishes at a later launch.

Rejected: wiping while a sync runs, because the running sync still holds its token and the bookmarks engine would upload every deletion to the account.

#### Scenario: Sign out
- **WHEN** the user signs out while a sync is in progress
- **THEN** Fir's bookmarks are cleared once that sync ends
- **AND** Zen still has all its bookmarks afterwards
