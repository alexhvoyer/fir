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
On iPhone the page sheet SHALL offer a medium detent and a top detent fitted to the measured content height (capped at 90% of the screen, only ever growing). The list SHALL scroll only where the sheet cannot grow further: at the top detent when the content is taller than the cap, and where the sheet has a single height (the card on iPad, an iPhone on its side). With VoiceOver on it SHALL scroll at every height. Otherwise, at the medium detent every swipe up SHALL raise the sheet and never scroll the list. When the sheet is lowered, its list SHALL return to the start. On iPad in regular width it SHALL use the large detent only.

Rejected: `.large` on iPhone, because at full height iOS swaps the glass for an opaque background in one frame and the controls change colour.
Rejected: `.fraction(0.9)`, because the content was taller and scrolled under the header.
Rejected: a list that scrolls at every height, because a swipe up sometimes scrolled it and sometimes raised the sheet (owner, 2026-12-31).
Rejected: one fixed height, because the medium height keeps the page in view.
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
- **THEN** a swipe up from medium raises the sheet to the cap with the list at its start, and only the next one scrolls the list

#### Scenario: Lower a scrolled sheet
- **WHEN** the list is scrolled at the top detent and the user drags the sheet down by its header to medium
- **THEN** the list goes back to its start, and the next swipe up raises the sheet again

#### Scenario: Single height
- **WHEN** the page sheet is open on iPad or on an iPhone on its side
- **THEN** the list scrolls to its last row

#### Scenario: Fold or unfold with the sheet raised
- **WHEN** the page sheet is at its top detent on an iPhone Duo and the user opens or closes the phone
- **THEN** the sheet still counts as raised, and a list taller than the new cap scrolls to its last row

### Requirement: Pushed pages in the page sheet draw their own header
Every page in the page sheet's navigation stack SHALL hide the navigation bar and draw its own header (address capsule on the root, back button and title on pushed pages), so the back button and header leave with the page on a swipe back. Swipe back SHALL stay enabled although the bar is hidden.

Rejected: hiding the bar only on the root page, because the back button jumped. Rejected: hiding the bar everywhere without re-enabling the gesture, because swipe back stopped working. Rejected: the capsule as the bar's principal item, because the back button stayed put and the capsule was clipped during the swipe.

#### Scenario: Swipe back from a pushed page
- **WHEN** the user opens connection details or Extensions from the page sheet and swipes from the left edge
- **THEN** the page, its back button and its header slide away together and the root page returns; the swipe can be called off

### Requirement: A zoomed sheet follows the finger down
While a finger is on a sheet that zooms out of the bar or a button (page menu, Settings, search sheet), Fir SHALL take the zoom transition off the sheet, so the standard sheet drag moves it: it follows the finger at every height, keeps its round corners and can be called off. A sheet dragged shut SHALL slide off the bottom of the screen. A sheet closed without a drag SHALL shrink back into its source.

Rejected: the zoom transition's own drag, because it closed a half-height sheet at once and shrank a raised one with its bottom cut square. Rejected: turning off only its swipe down recognizer, because the standard drag then still closed through the zoom. Rejected: a plain sheet without the zoom, because the menu should grow out of the bar.

#### Scenario: Pull the page menu down and back
- **WHEN** the user drags the half-height page menu down, holds it and moves it back up
- **THEN** the menu follows the finger all the way and stays open

#### Scenario: Pull a raised page menu down
- **WHEN** the user drags the page menu down from its top detent
- **THEN** it moves whole, with round corners at every step, and a flick down slides it off the screen

#### Scenario: Close by a tap after a drag
- **WHEN** the user calls a drag off and then taps outside the menu
- **THEN** the menu shrinks back into the address capsule

### Requirement: The bar is whole as soon as a zoomed sheet has left
UIKit hides the view a zoomed sheet grew out of until the sheet's transition ends, about a second after it looks done, and draws a copy cut to the old bounds meanwhile. Fir SHALL give the bar a fresh view of that source as the sheet lands or starts to slide away, so the capsule shows at once and moves uncut. A bar swipe already under way SHALL go on, and a button being pressed SHALL still act: the swap waits for the finger to lift.

Rejected: only renaming the transition source, because UIKit kept the view hidden and the capsule vanished for about 0.35 s.

#### Scenario: Swipe the bar right after closing the menu
- **WHEN** the user taps the page menu shut and at once swipes the bar sideways
- **THEN** the address capsule moves with the finger with both its ends whole, and never blinks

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
