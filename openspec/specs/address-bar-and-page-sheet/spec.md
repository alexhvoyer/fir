# address-bar-and-page-sheet Specification

## Purpose
The bottom bar collapses into a pill as the user scrolls, and the page sheet (from the menu button or a long press on the address) holds the page's actions and the site's settings. These requirements keep the bar steady at the end of a page, make the page sheet feel like Safari's sheet, and stop a closing sheet from floating over the tab overview.

## Requirements

### Requirement: Bar holds still at the end of a page
While the selected page sits at its end or bounces past it (offset within 2 pt of the maximum, content taller than the view), Fir SHALL ignore scroll offset changes for collapsing or expanding the bar, and the bar SHALL keep the state it had. At the end the offset is moved by the bar's own inset and the rubber-band bounce, not the finger; this shows only on a real iPhone.

Rejected: making the bar react to offset changes at the end (for example "expand at bottom" via scroll deltas) without a phone check, because following them flipped the bar between pill and full several times a second and shook the page.

#### Scenario: Hold at the end of a long page
- **WHEN** the user scrolls to the very end of a long page and holds
- **THEN** the bar stays as it is and the page stays still

### Requirement: Page sheet top detent fits its content
On iPhone the page sheet SHALL offer a medium detent and a top detent fitted to the measured content height (capped at 90% of the screen, only ever growing), with list scrolling off while the content fits under the cap. On iPad in regular width it SHALL use the large detent only.

Rejected: `.large` on iPhone, because at full height iOS swaps the glass for an opaque background in one frame and the controls change colour.
Rejected: `.fraction(0.9)`, because the content was taller and scrolled under the header.
Rejected: disabling scroll only at the top detent, because the swipe that reached the top had already scrolled the list, leaving it frozen half under the header.
Rejected: `.presentationContentInteraction(.resizes)`, because the list scrolled before the sheet moved and the sheet edge then jumped.

#### Scenario: Swipe the sheet up
- **WHEN** the user drags the page sheet from medium to the top
- **THEN** the sheet follows the finger, stops at the height that shows all rows, keeps its glass, and the list does not scroll under the header

#### Scenario: Content grows
- **WHEN** a row is added to the page sheet (for example an add-on shown in the page menu)
- **THEN** the top detent grows to fit it without code changes

#### Scenario: Content taller than the cap
- **WHEN** the content exceeds 90% of the screen (small screen, large text)
- **THEN** the top detent stops at the cap and the list scrolls

### Requirement: Pushed pages in the page sheet draw their own header
Every page in the page sheet's navigation stack SHALL hide the navigation bar and draw its own header (address capsule on the root, back button and title on pushed pages), so the back button and header leave with the page on a swipe back. Swipe back SHALL stay enabled although the bar is hidden.

Rejected: hiding the bar only on the root page, because the back button jumped. Rejected: hiding the bar everywhere without re-enabling the gesture, because swipe back stopped working. Rejected: the capsule as the bar's principal item, because the back button stayed put and the capsule was clipped during the swipe.

#### Scenario: Swipe back from a pushed page
- **WHEN** the user opens connection details or Extensions from the page sheet and swipes from the left edge
- **THEN** the page, its back button and its header slide away together and the root page returns; the swipe can be called off

### Requirement: Closing sheet never floats over the tab overview
When a page transition (lift to the tab overview, swipe, close) starts while a zoom sheet is still closing into the bar, Fir SHALL hide, via `isHidden`, every window subview that holds neither the app's root view nor the presenting view, and show them again when the sheet's dismissal completes. On iOS 26 the closing morph is drawn in window-level views outside the app's view hierarchy; their layout is UIKit's, not public.

Rejected: fading only the sheet's container, because the address capsule lives in the morph container and stayed. Rejected: animating alpha on the transient layers, because the morph container ignores it and the capsule stayed half visible.

#### Scenario: Close the page menu and lift at once
- **WHEN** the user closes the page menu and immediately lifts the page into the tab overview
- **THEN** nothing, including the address capsule, is left floating over the workspace switcher

### Requirement: Bottom bar gives way to the find bar
While the system's find bar is up, Fir's bar at the bottom of the screen SHALL fade out and take no touches, and SHALL come back when find ends for any reason. A bar at the top of the screen, and the Duo's button column, SHALL stay, because the find bar does not cover them.

Rejected: a morph between the two bars, because iOS draws the find bar in the keyboard's window, out of Fir's reach.

#### Scenario: Keyboard put away during find
- **WHEN** the user presses the search key and the find bar drops to the bottom of the screen
- **THEN** only the find bar is there, with nothing of Fir's bar under it

#### Scenario: Find closed
- **WHEN** the user closes find, or the page opens a new tab
- **THEN** Fir's bar is back
