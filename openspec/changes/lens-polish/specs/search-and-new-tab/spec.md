## ADDED Requirements

### Requirement: Search panel over the keyboard
On an upright iPhone, Search Sheet style SHALL show search as a panel that rises with the keyboard, not as a sheet. The field SHALL sit right above the keyboard. Above it, the panel SHALL hold what the search sheet showed: the start page rows when the field is empty, and results as the user types, scrolling within one fixed height that never grows. Over a page, the page SHALL step back behind the panel, dimmed, as behind the search sheet. The panel SHALL close on Cancel, a tap on the dimmed page, a drag down on the field, a drag down on its content from the content's top (a drag down elsewhere scrolls the content), putting the keyboard away, and on opening a result or tile. On closing, the panel SHALL go down with the keyboard. iPad and an iPhone on its side SHALL keep the search sheet. On the phone, the panel SHALL appear without the main-thread stall that the sheet causes, measured with FrameMeter against the sheet on the same build.

Rejected: keeping the sheet and speeding it up, because keyboard prewarming and a lazy results list did not help (2026-11-04), and the 2026-11-10 phone pass found the remaining time in the sheet presentation and the keyboard.
Rejected: growing the panel to the full screen on a pull up, because it could not then be swiped down closed (owner, 2026-12-18). Leaving the page in place was dropped the same day: the owner wanted the recede back, as in Lens.

#### Scenario: New tab from the bar
- **WHEN** Search Sheet style is on, the phone is upright and the user taps +
- **THEN** the panel and the keyboard rise together, the field sits above the keyboard, and the start page rows show above it

#### Scenario: Close by tapping the page
- **WHEN** the panel is up and the user taps the dimmed page above it
- **THEN** the panel goes down with the keyboard and the page is as it was

#### Scenario: Drag called off
- **WHEN** the user drags the panel partway down and lets it go back
- **THEN** the panel and the keyboard stay where they were

#### Scenario: Turn the phone
- **WHEN** the panel is up and the user turns the phone on its side
- **THEN** the search moves into the sheet, never both at once

#### Scenario: Intelligence Search from the panel
- **WHEN** the user starts an Intelligence Search from the panel
- **THEN** the panel closes and Intelligence Search opens as it does after the sheet today

## MODIFIED Requirements

### Requirement: Search Sheet style opens search at once
In Search Sheet style, a new-tab request (+, the tab menu, a swipe past the last tab) SHALL open search with the keyboard up: the search panel on an upright iPhone, the search sheet elsewhere. A blank tab SHALL show only the sprig, and arriving on one SHALL bring search up; a dismissed search SHALL stay down so the deck and settings stay reachable.

#### Scenario: Swipe past the last tab
- **WHEN** Search Sheet style is on and the user swipes the bar past the last tab and lets go
- **THEN** search opens for a new tab

### Requirement: Address edited in the bar in Start Page style
In Start Page style, wherever the address bar sits at the bottom of the screen, tapping the address SHALL put the search field in the bar's place with no sheet, the keyboard rising at once, and Cancel where the tabs button was. Where the bar sits at the top (iPhone on its side, iPad) Fir SHALL use the search sheet, and turning the phone with the field in the bar SHALL move the search into the sheet, never both at once. Search Sheet style SHALL edit the address in its own search, the panel or the sheet. New-tab requests from outside the bar (Command-T, the New Private Tab quick action, the Search and New Private Tab controls) SHALL open Search Sheet style's search, the panel on an upright iPhone; the New Tab control and quick action follow the New Tab style instead.

Rejected: making Search Sheet style edit in the bar as well, because the owner wants both styles kept distinct.
Rejected: drawing the field inside the page view, because that view ignores the keyboard and the field sat under it.

#### Scenario: Tap the address
- **WHEN** Start Page style is on, the phone is upright and the user taps the address
- **THEN** the field takes the bar's place, rides up on the keyboard, and no sheet appears

#### Scenario: Turn the phone
- **WHEN** the field is in the bar and the user turns the phone on its side
- **THEN** the search moves into the sheet

### Requirement: Screen recedes behind the search sheet
When the search sheet opens over a page, the screen behind it SHALL step back: scaled down about its bottom edge with rounded corners, on black, as a Core Animation spring. The search panel SHALL recede the page the same way, as a snapshot under the panel. It SHALL NOT recede with Reduce Motion, after a swipe to a new tab, or for the search in the bar. It SHALL return when the sheet starts to leave, and during a swipe down it SHALL follow the finger. UIKit recedes the presenter only for a full-height sheet, so this is a custom effect.

Rejected: SwiftUI `scaleEffect` and `clipShape` on the page, because the animation runs on the main thread while it builds the sheet and keyboard, and the open dropped frames on a phone.

#### Scenario: Open search over a page
- **WHEN** Reduce Motion is off and the user opens the search sheet over a page on an iPad
- **THEN** the page shrinks back with rounded corners behind the sheet and returns when it closes

#### Scenario: Reduce Motion
- **WHEN** Reduce Motion is on and the search sheet opens
- **THEN** the screen behind does not recede

#### Scenario: Panel
- **WHEN** the search panel opens over a page on an upright iPhone
- **THEN** the page steps back behind it, dimmed, follows a drag down on the panel, and returns as the panel closes

### Requirement: Address search sheet grows out of the bar's glass
Where the search sheet is used, the search sheet for editing the address SHALL zoom out of the address capsule's glass and shrink back into it, glass to glass, in light and dark mode and on light and dark pages alike. The page menu SHALL do the same on every device. With Reduce Motion they SHALL slide up as plain sheets. The bar's capsules SHALL NOT sit in a glass effect container, and the zoom source SHALL be the glass itself.

Rejected: a glass effect container around the current and neighbour capsules, because the zoom source then had to sit inside the glass and UIKit filled the closing morph with black in dark mode; the cost is that a swipe neighbour no longer merges liquidly with the capsule.
Rejected: adding the container only while swiping, because inserting it re-rendered the glass and the capsule washed out.
Rejected: sliding the sheet when the page and app shades differ, and giving the sheet the page's colour scheme, because neither removed the black and the root cause was the container.

#### Scenario: Dark mode on a light page
- **WHEN** the system is in dark mode, a light page is shown, and the user opens and closes the page menu
- **THEN** the sheet grows out of the bar's glass and melts back into it with no black capsule
