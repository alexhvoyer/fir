## MODIFIED Requirements

### Requirement: Bookmark actions on cards and in search
Fir SHALL offer Save or Unsave in the top row of a tab card's menu, and list matching bookmarks in search as the user types, labelled "Bookmarks" beside the host.

#### Scenario: Search finds a bookmark
- **WHEN** the user types part of a bookmarked page's title in search
- **THEN** the bookmark is listed with "Bookmarks" beside its host

#### Scenario: Save from a card
- **WHEN** the user long-presses a regular tab's card and taps Save
- **THEN** the page is bookmarked and the confirmation capsule says Bookmark Added
