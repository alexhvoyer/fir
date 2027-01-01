## ADDED Requirements

### Requirement: One header look in every menu
In every Fir menu, sheet and settings screen, rows that scroll under a header or a search field SHALL go under it with the system's automatic scroll edge effect: blurred, with the thin line iOS Settings draws. A header Fir draws itself (the page menu's address, its pushed pages, the search field in the sheet and in the panel) SHALL be a safe area bar, which takes that effect, and SHALL have no backing or fade of its own. While a list cannot scroll, its header SHALL draw no effect.

The tab overview keeps the soft effect under its glass buttons (see tab-overview). The link sheet's header lies over a web page and takes the page's colour.

Rejected: a fade mask under the page menu's address, because it matched no other screen and left a strip of another colour on iPad (2026-12-31).
Rejected: the soft style under the page menu's address, because the rows showed through the capsule.

#### Scenario: Page menu beside Settings
- **WHEN** the user scrolls the page menu at its full height, then opens Settings and scrolls it
- **THEN** rows blur under the address as they do under the Settings title, with the same thin line

#### Scenario: Search panel
- **WHEN** the search panel's rows reach its field
- **THEN** they blur under the field and are not cut off in a straight line above it
