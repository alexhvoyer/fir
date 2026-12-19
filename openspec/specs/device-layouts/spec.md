# device-layouts Specification

## Purpose
Fir adapts its bar, buttons and tab overview to the screen it runs on: a Safari-style toolbar across the top of a full-width iPad, and a side column of buttons beside the iPhone Duo's camera column, following Apple's guidelines for that device. iPhones keep their own layout, with the bar at the bottom upright and at the top on their side.

## Requirements

### Requirement: iPad toolbar across the top
On a full-width iPad, upright and on its side, Fir SHALL show one toolbar row across the top as Safari does on iPad: back and forward on the left, the address centred on the screen, + and the tabs button on the right, with the page starting under the row. The band behind the row SHALL take the page's theme colour, else its background colour, and hide content scrolled under it. In a narrow Split View column Fir SHALL behave as on an iPhone. iPhones are unchanged.

Rejected: the iPhone landscape layout on iPad (a floating pill capped in width and centred in the space left of the buttons, so the address sat off the screen's middle), and keeping that pill while only centring it. Also rejected: the iPhone bottom bar on an upright iPad.

#### Scenario: Upright full-width iPad
- **WHEN** Fir runs full screen on an upright iPad
- **THEN** the bar is a toolbar across the top with the address centred on the screen, not a bottom bar

#### Scenario: Toolbar colour
- **WHEN** the page is GitHub in dark appearance, or Wikipedia in light
- **THEN** the band behind the toolbar is dark, or light, to match the page

#### Scenario: Split View
- **WHEN** Fir runs in a narrow Split View column beside another app
- **THEN** it lays out as on an iPhone, with the bar at the bottom

### Requirement: Pins column on wide screens
On a full-width iPad, upright too, and on wide screens in landscape, the tab overview SHALL show a Zen workspace's essentials and pinned tabs in a column left of the deck or grid, the same layout as on the iPhone Duo's open screen. A narrow Split View column SHALL keep the row above the cards.

#### Scenario: Upright iPad with a Zen workspace
- **WHEN** the user opens the tab overview of a Zen workspace on an upright full-width iPad
- **THEN** its essentials and pins stand in a column left of the deck or grid

### Requirement: Side column beside a camera column
When the screen has a camera column down one side only, as on both of the iPhone Duo's screens, Fir SHALL put its buttons in that column, level with the bar: + and Tabs on a page, and Settings and + (and the folders button when the workspace has folders) in the tab overview. This SHALL apply on the Duo's inner screen in landscape too, so the buttons stay put when the device opens. An iPhone on its side, inset on both sides, SHALL NOT count as having a side column. Both of the tab overview's column buttons MUST respond to taps.

Rejected: Safari's layout on the Duo (a top bar with the page under the column), because the buttons jumped from the column to the top when the phone opened. The HIG asks for controls to stay on the side on the inner display in landscape. Do not bring the top bar back on the Duo.

#### Scenario: Duo outer screen
- **WHEN** Fir shows a page on the Duo's outer screen
- **THEN** + and Tabs sit in the camera column, and the address bar has no tabs button

#### Scenario: Duo inner screen in landscape
- **WHEN** the Duo is open and on its side
- **THEN** the buttons stay in the camera column and the bar does not move to the top

#### Scenario: iPhone on its side
- **WHEN** an iPhone with insets on both sides is turned on its side
- **THEN** the bar moves to the top with the tab strip, and no side column is used

### Requirement: Back and Forward in the side column
Beside a camera column, Back and Forward SHALL be a vertical capsule in the column above + and Tabs, shown only when the page can go back or forward, and the address bar SHALL carry no history buttons, so the address capsule widens. The column buttons SHALL fade away as the bar collapses on scroll.

Rejected: a system toolbar (NavigationStack with a toolbar) for the column, because it cannot follow the bar's collapse, lift and swipe, and needs the page inside a navigation container. The owner chose to keep it custom; do not propose it again.

#### Scenario: Page with history on the Duo
- **WHEN** the user has followed a link on the Duo
- **THEN** Back shows in the column above +, and the address bar has no Back button

### Requirement: Column takes the page's colour
When the page stops at the camera column, the column SHALL be filled with the page's own background colour, the system background behind an error page, and the start page's grey behind a blank tab. The fill SHALL fade with the bar during transitions, so it never hides the tab overview behind a shrinking page.

Rejected: a fixed grouped-background fill, because it read as a black bar beside the page in dark appearance. Also rejected: laying the page out under the column through WebKit's obscured content insets, because side insets do not narrow WebKit's layout and content went under the camera.

#### Scenario: Dark page on the Duo outer screen
- **WHEN** Full-Width Pages is off and a dark page is shown
- **THEN** the camera column shows the same dark colour as the page

#### Scenario: Shrinking a light page
- **WHEN** the user shrinks a light page (Wikipedia) into the tab overview on the Duo
- **THEN** the overview shows behind the shrinking page, not the page's colour over the whole screen

### Requirement: Full-Width Pages
Settings > General SHALL offer Full-Width Pages only when the screen has a side camera column, and it SHALL start on. When on, pages, the start page and the tab overview's cards SHALL all run under the camera column, with the column buttons floating over them and the bottom bars kept clear of the column. When off, page and tab overview SHALL both stop at the column. One setting MUST govern page and overview together.

Rejected: a version where the overview stopped at the column (and clipped the neighbour card to it) while pages ran under it, because the owner wants one rule for both.

#### Scenario: Option on
- **WHEN** Full-Width Pages is on and the user opens a page on the Duo
- **THEN** the page fills the screen under the column, and + and Tabs float over it

#### Scenario: Option off
- **WHEN** Full-Width Pages is off
- **THEN** both the page and the tab overview stop at the column

#### Scenario: No column
- **WHEN** Settings > General is opened on an iPhone, an iPad, or the Duo's inner screen upright
- **THEN** Full-Width Pages is not listed

### Requirement: Fir's own content may sit under the column
With Full-Width Pages on, Fir's own grid and start page SHALL run under the camera column like pages do, even where a control lands under it.

Rejected: padding the grid or the start page clear of the column. The owner chose to keep the outer screen's top-right grid cell close button and the inner screen's start page sign-in card close button under the column. Do not re-propose it.

#### Scenario: Grid under the column
- **WHEN** Full-Width Pages is on and the grid overview is open on the Duo's outer screen
- **THEN** the top-right cell runs under the column, its close button included

### Requirement: Camera clearance for full-width pages
With Full-Width Pages on beside a camera column, Fir SHALL move a site's top-bar controls out from under the camera pill while the rest of the page stays full width, trying in order: padding the row, narrowing it, then shifting the control or its nearest group into free space. A step that shrinks a picture, newly cuts text or newly overlaps parts SHALL be undone. With the option off, or on a device without a side column, pages SHALL be untouched.

#### Scenario: Wikipedia on the Duo outer screen
- **WHEN** Full-Width Pages is on and en.m.wikipedia.org is open on the Duo's outer screen
- **THEN** its search and account buttons sit left of the camera pill and open, and the header's background and the article stay full width

#### Scenario: Inner screen's shorter pill
- **WHEN** the same pages are open on the Duo's inner screen
- **THEN** the shorter pill there leaves ebay.com's search field full width

#### Scenario: What is left alone
- **WHEN** a covered control sits in a sideways-scrolling row, or in page content below the top bar area
- **THEN** Fir leaves it as it is

### Requirement: On-device model as the last step of camera clearance
If a pinned or header bar is still covered after the rules, Fir SHALL try a few options on the page (hiding or narrowing one thing, or two small ones) and keep only those that clear the bar. It SHALL apply a harmless one directly (a narrowed field, or a button's text beside its icon hidden), and otherwise let the on-device language model choose one working option or change nothing.

Rejected: letting the model write the changes itself (shift, hide or shrink with pixel values), because it swapped ids and numbers, fixed none of the tested sites and was slow. Also rejected: narrowing the whole page as a fallback, and a disk cache of model picks, because it outlived clearing history and a page timing a cached answer could recognise the device.

#### Scenario: Private tabs and clearing data
- **WHEN** a private tab needs a pick, or the user clears history or website data
- **THEN** private tabs neither read nor store picks, and clearing forgets every remembered pick; picks are kept in memory only

### Requirement: Grid on the Duo's open screen
On a wide screen that is not in landscape (the Duo's open screen beside its column), the grid tab overview SHALL use cells at least 260 points wide, about three per row, shaped like a wide page. iPhone and iPad grids are unchanged.

#### Scenario: Grid on the open Duo
- **WHEN** the user opens the grid overview on the Duo's open screen
- **THEN** it shows three wide, page-shaped cells per row, as in Safari, and a page opens from its cell and shrinks back into it without a jump

### Requirement: Page covers its card in wide transitions
When a page shrinks into its card or grows out of it, the page SHALL scale to cover the card in both width and height, cropped from the top left as the card's picture is, and transition frames SHALL use the page's actual width beside a camera column, not the screen's.

#### Scenario: Landscape shrink
- **WHEN** the user shrinks a page into its card on the Duo's inner screen or on an iPhone on its side, in Cards or Grid
- **THEN** no black strip shows below the page, and on the Duo the page lands on its card without a sideways jump and nothing draws over the camera column

### Requirement: Tab overview settings on an iPhone on its side
On an iPhone, upright and on its side, the tab overview SHALL put Settings (and the folders button) at the left of the bottom bar, and the settings sheet SHALL zoom out of that button and back into it.

#### Scenario: Opening Settings from the landscape overview
- **WHEN** the user taps Settings in the tab overview on an iPhone on its side
- **THEN** the button sits at the left of the bottom bar and the sheet zooms out of it, instead of sliding down
