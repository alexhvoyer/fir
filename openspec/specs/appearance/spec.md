# appearance Specification

## Purpose
Fir's look outside onboarding: which accent colour the app uses by default and where it shows, which font a heading takes, and how site icons stay visible in dark appearance. These keep Fir's pine and teal brand in the everyday screens, not only in onboarding.

## Requirements

### Requirement: Pine accent by default
Fir SHALL use the brand's pine as the accent until the user picks another in Settings > Appearance > Accent Color. System SHALL stay one of the choices and mean no accent colour: the text colour, black in light appearance and white in dark (owner, 2026-12-19). With System, switches SHALL keep iOS green and a filled button's label SHALL take the background colour, so neither turns white on white. Teal SHALL be the brand's teal, not the system colour. The accent SHALL reach everything that follows the SwiftUI tint, including onboarding's Continue, links, switches, prominent buttons and the address bar's loading line.

The accent SHALL also be every window's UIKit tint (the app's windows and the lock window), because list row icons follow that tint, not SwiftUI's.

Rejected: reading `Color.accentColor` for the loading line, because it comes from the asset catalog and stayed blue whatever the user picked.

#### Scenario: Fresh install
- **WHEN** a new user goes through onboarding and opens a page
- **THEN** Continue, the switches and the loading line under the address are pine, not blue

Rejected: System as iOS blue, because Fir has no app-wide blue to fall back to (owner, 2026-12-19).

#### Scenario: System picked
- **WHEN** the user sets Accent Color to System in dark appearance
- **THEN** links, the Settings icons and the loading line turn white, switches that are on are green, and Continue is white with dark text

### Requirement: Red swipe delete
A swipe button that deletes or removes a row SHALL be red with a trash icon in every list, whatever the accent. A destructive role alone is not enough: the button takes the accent, green with Pine and white on white with System in dark appearance.

#### Scenario: Removing an extension with System
- **WHEN** Accent Color is System in dark appearance and the user swipes an add-on left in Settings > Extensions
- **THEN** the Remove button is red with a white trash icon

### Requirement: Accent in the page menu
In the page menu, the icons of the list rows (Translate, Extensions, the site settings) SHALL take the accent in one rendering, while the action tiles (Find, Pin and the rest) SHALL stay neutral, as the system share sheet's actions are. An add-on's row SHALL keep the add-on's own icon. A destructive row SHALL stay red.

#### Scenario: Opening the page menu
- **WHEN** the user opens the page menu on a page that can be translated
- **THEN** the Translate icon is drawn in the accent like the other row icons, and the tiles above stay grey

### Requirement: Accent icons in Settings
The rows of the main Settings page and of its search results SHALL show each page's outline symbol in the accent colour, with no coloured tile behind it, and SHALL follow a change of Accent Color at once (owner, 2026-12-19).

Rejected: the coloured tiles of the iOS Settings app (looked dated to the owner), symbols each in its own colour, and grey symbols (2026-12-19).

#### Scenario: Changing the accent
- **WHEN** the user picks Purple under Appearance > Accent Color and goes back
- **THEN** every page icon on the main Settings page is purple, drawn as an outline without a tile

### Requirement: Brand face for large headings only
Bricolage Grotesque SHALL be used only for a screen's large heading: onboarding and What's New titles, the start page's welcome, workspace and Private titles in the overview, the lock screen and the Intelligence Search headline. Section headings, card titles, lists and controls SHALL use the system font.

#### Scenario: Start page
- **WHEN** the user opens the start page
- **THEN** Bookmarks, Frequently Visited and Recently Visited and the sign-in card's title are in the system font

### Requirement: Site icons visible in dark appearance
A site icon whose marks are dark on a clear background SHALL get a light rounded plate in dark appearance, so it does not vanish into the background. Other icons, and every icon in light appearance, SHALL be drawn as they are.

#### Scenario: Black logo in the dark grid
- **WHEN** dark appearance is on and a tab's site has a black logo on a transparent icon
- **THEN** its icon under the grid cell shows on a light plate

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
