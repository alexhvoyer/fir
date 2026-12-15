# appearance Specification

## Purpose
Fir's look outside onboarding: which accent colour the app uses by default and where it shows, which font a heading takes, and how site icons stay visible in dark appearance. These keep Fir's pine and teal brand in the everyday screens, not only in onboarding.

## Requirements

### Requirement: Pine accent by default
Fir SHALL use the brand's pine as the accent until the user picks another in Settings > Appearance > Accent Color. System (blue) SHALL stay one of the choices. Teal SHALL be the brand's teal, not the system colour. The accent SHALL reach everything that follows the SwiftUI tint, including onboarding's Continue, links, switches, prominent buttons and the address bar's loading line.

The accent SHALL also be every window's UIKit tint (the app's windows and the lock window), because list row icons follow that tint, not SwiftUI's.

Rejected: reading `Color.accentColor` for the loading line, because it comes from the asset catalog and stayed blue whatever the user picked.

#### Scenario: Fresh install
- **WHEN** a new user goes through onboarding and opens a page
- **THEN** Continue, the switches and the loading line under the address are pine, not blue

#### Scenario: System picked
- **WHEN** the user sets Accent Color to System
- **THEN** those places turn system blue

### Requirement: Accent in the page menu
In the page menu, the icons of the list rows (Translate, Extensions, the site settings) SHALL take the accent in one rendering, while the action tiles (Find, Pin and the rest) SHALL stay neutral, as the system share sheet's actions are. An add-on's row SHALL keep the add-on's own icon. A destructive row SHALL stay red.

#### Scenario: Opening the page menu
- **WHEN** the user opens the page menu on a page that can be translated
- **THEN** the Translate icon is drawn in the accent like the other row icons, and the tiles above stay grey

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
