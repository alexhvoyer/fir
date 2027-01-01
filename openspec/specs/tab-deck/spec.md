# tab-deck Specification

## Purpose
The card deck is Fir's default tab overview: the page shrinks onto its card, cards are swiped through one at a time, and the page grows back out of a tapped card. It aims to feel like Safari's tab overview, and the workspace switcher in its bottom bar imitates Safari's tab-group lens.

## Requirements

### Requirement: Deck layout and gestures
Fir SHALL show a workspace's tabs as a deck of page-shaped cards: the focused card in front, later cards sliding in from the right over it, earlier cards tucked on the left. A Zen folder SHALL show as one stack that fans out into its cards when tapped. Swiping up and pulling down SHALL act on the card under the finger, any card on screen, not only the front one. A drag the system takes away SHALL put the card back in place. Closing a card that is not in front SHALL leave the front card where it is.

A swipe up SHALL let the user feel the point where letting go closes the card, by haptics alone (owner, 2026-12-19).

Rejected: the card hopping higher past that point, because the owner found the jump looked off (2026-12-19).

Rejected: closing only the front card on a swipe up, because the owner found it not native to have to bring a visible card to the front first (2026-12-19).

#### Scenario: Swiping through the deck
- **WHEN** the user swipes the deck sideways
- **THEN** the cards move with the finger and settle with one card in front

#### Scenario: Closing and opening a card by dragging
- **WHEN** the user swipes a card up, the front one or a neighbour showing at the side
- **THEN** that card leaves and its tab closes, and the front card stays in front; a folder's stack does not close this way
- **WHEN** the user pulls a card down
- **THEN** that card's tab opens

#### Scenario: Feeling where a swipe up closes
- **WHEN** the user swipes a card up
- **THEN** small ticks are felt every few points the card travels, close together but not continuous
- **WHEN** the card passes the point where letting go closes it
- **THEN** a double pulse, as the system's success haptic, is felt and the ticks stop; the card itself keeps following the finger
- **WHEN** the user drags it back below that point
- **THEN** the ticks come back, and letting go keeps the tab

#### Scenario: Folder stack
- **WHEN** the user taps a Zen folder's stack
- **THEN** it fans out into its cards, and the folder's title menu collapses it again

### Requirement: Hand-built page-to-card transition
Fir SHALL animate between the page and its card with its own transition: a snapshot of the page, masked to the card's rounded shape and scaled onto the card's frame, driven by a spring tuned against Safari. Sheets (page menu, search, settings) SHALL keep the system zoom transition.

Rejected: presenting the page as a fullScreenCover with the system zoom navigation transition, because its duration, curve and dimming cannot be tuned (the close was slower than Safari), an opaque cover let the deck disappear behind a fast close, the moved web view showed blank on the device, and its interactive close only follows a pull down, not a swipe up on the bar.

#### Scenario: Opening and closing a card
- **WHEN** the user taps a card
- **THEN** the page grows out of that card to full screen
- **WHEN** the user closes the page to the overview
- **THEN** it shrinks back onto the same card

#### Scenario: Reduce Motion
- **WHEN** Reduce Motion is on and the user opens or leaves a page
- **THEN** the page switches without the card morph

### Requirement: Fresh card picture at every transition
Fir SHALL take a new snapshot of the page at the start of every page-to-deck transition, unless the tab already has a picture and is still loading, so the card never jumps to an outdated image when the transition ends. Fir SHALL also refresh the picture shortly after the page's scrolling goes idle and after a load finishes.

Rejected: refreshing only after touches, because a playing video changes the page with no touch at all; a periodic timer, because of heat. Do not skip the transition snapshot to save its cost.

#### Scenario: Page changed without outer scroll
- **WHEN** a page changed by scrolling an inner element, closing an in-page sheet or playing video, and the user goes to the deck
- **THEN** the card shows the page as it is now, not as it was at load

#### Scenario: Tab still loading
- **WHEN** a restored tab with a saved picture has not painted yet and the user goes to the deck
- **THEN** the card keeps the saved picture

### Requirement: Deck under the page follows the current layout
While a page covers the deck, Fir SHALL place the deck at the selected tab's slot read from the current layout, not at a stored scroll position, so the page always shrinks onto its own card.

Rejected: drawing the deck under the page from the stored position, because a sync that folds a Zen folder into a stack changes the layout first and the position one update later, and the card's measured frame stayed stale.

#### Scenario: Sync changes the layout under the page
- **WHEN** the user is signed in with a Zen folder in the workspace, launches Fir and taps the tabs button at once while the sync folds the folder into a stack
- **THEN** the page shrinks straight onto its card, without landing beside it first

### Requirement: Deck holds still while a page grows from a side card
When the user opens a card that is not in front, Fir SHALL keep the deck where it is while the page grows out of that card, and SHALL centre the deck on the selected card only once the page covers it.

#### Scenario: Tapping a side card
- **WHEN** the user taps a card beside the front one
- **THEN** the page grows out of that card and the front card does not snap aside first

### Requirement: Saved picture over a reloading tab
When a tab reloads after a launch or after its web content process ended, Fir SHALL show the tab's saved picture over it until the page has painted (shortly after the load finishes, at most about 4 seconds), then fade it out. The picture SHALL let touches through, and the user's first drag on the page SHALL remove it at once. When the page in front loses its web content process, its saved picture SHALL cover it while it reloads, or the site's icon when the picture is of another page. A page that keeps crashing SHALL show an error with Try Again.

Rejected: treating the first content-size change after commit as painted, because the picture then faded into a page's grey loading skeleton with images popping in. Rejected: making the picture take touches.

#### Scenario: Scrolling during the reload
- **WHEN** the saved picture still covers a reloading page and the user starts to scroll
- **THEN** the picture goes away and the user sees the live page they are moving

#### Scenario: Passive reload
- **WHEN** the user does not touch the reloading page
- **THEN** the picture stays until the page has painted, then fades out without a white flash

### Requirement: Workspace switcher pill and lens
The workspace switcher in the overview's bottom bar SHALL show the selected workspace as a drawn capsule (a flat fill, not glass) with its title. While the user drags the switcher, the capsule SHALL rise into a lens that magnifies and bends, near its rim only, a solid-coloured copy of the labels passing under it; letting go SHALL ease the lens back down as the strip settles on the nearest workspace. The title and the lens copy SHALL swap without a crossfade.

Rejected: glass for the pill or lens in any form (clear glass over the bar showed an empty frosted pill on the device, because glass does not see another glass's content on hardware; a glass pill at rest showed dark fades at its ends; bar glass as a background left the labels faint). Rejected: colour fringes or smeared sampling in the lens shader, which read as doubled text. Rejected: wrapping the bottom bar in a GlassEffectContainer, which drew the pill under the glass.

#### Scenario: Dragging the switcher
- **WHEN** the user drags along the switcher
- **THEN** the pill grows into a lens with a lit rim, the labels under it are magnified without doubling, and the workspaces follow the finger

#### Scenario: Letting go
- **WHEN** the user lifts the finger
- **THEN** the lens eases down into the pill as the strip settles, with no jump and no doubled title

### Requirement: Cards mark tabs whose page is not in memory
A tab that has an address but no page in memory SHALL show a `moon.zzz` symbol after its title, on its card in the deck and on its cell in the grid. The symbol SHALL go once the tab holds its page again. A tab without an address SHALL NOT show it.

Rejected: marking only tabs unloaded by Unload Other Tabs or Unload Tab, because restored tabs reload when opened too, and the owner wants every such tab marked.

#### Scenario: After Unload Other Tabs
- **WHEN** the user picks Unload Other Tabs and opens the deck
- **THEN** every card except the one in front shows the moon after its title

#### Scenario: After a relaunch
- **WHEN** Fir relaunches with several tabs and the user opens the deck
- **THEN** every card except the tab in front shows the moon

#### Scenario: Opening a marked tab
- **WHEN** the user opens a card that shows the moon and returns to the deck
- **THEN** that card no longer shows it

#### Scenario: Blank tab
- **WHEN** a new tab has no address yet
- **THEN** its card shows no moon

### Requirement: Long press on a card opens its menu
A long press on the front tab card in the deck SHALL open the system context menu, lifting the card alone in its rounded shape as its preview, with the tab menu that the deck and grid share. A side card SHALL open no menu on a hold, except with VoiceOver on, which cannot swipe the deck. From the hold until it lands the card SHALL be one opaque object: nothing shows through it, and no second copy of it stands at its old place. Once the menu closes, no copy of the card SHALL stay over a page that opens or a deck that moves; an action that moves or closes the card runs after the card has landed. Tab cards SHALL have no chevron or menu on their title. A folder stack SHALL keep the menu on its name. The menu SHALL NOT stop the deck's sideways swipe or the card's up and down drags: a drag that starts before the menu opens SHALL stay a drag.

Rejected: keeping the title menu next to the long press, because the owner chose one place for the menu (2026-12-18).

Rejected: the menu on side cards (the system lifts the card over its neighbours in one frame and drops it back as abruptly); SwiftUI's `contextMenu` (the system fades the card it lifts and leaves a copy behind for up to a second); a second card image under it (the owner saw two copies of the site, 2026-12-23).

#### Scenario: Touch and hold a side card
- **WHEN** the user touches and holds a card tucked at the side
- **THEN** no menu opens and the card stays under its neighbour

#### Scenario: Open the card right after its menu
- **WHEN** the user closes the menu and at once taps the card
- **THEN** the page grows out of the card with no copy of the card over it

#### Scenario: Touch and hold a card
- **WHEN** the user touches and holds the front card
- **THEN** the card lifts alone and the menu shows Pin, Bookmark and Share in a row above the other tab actions

#### Scenario: Lift and land
- **WHEN** the menu opens and closes
- **THEN** the card moves as one opaque picture, its old place empty while it is lifted, and the neighbour comes back over it as it lands

#### Scenario: Swipe right after touching down
- **WHEN** the user touches a card and at once swipes the deck sideways
- **THEN** the deck moves with the finger and no menu opens

#### Scenario: Title
- **WHEN** the user taps a tab card's title
- **THEN** no menu opens; the tap opens the tab as a tap on the card does

### Requirement: Backdrop from the front card
Behind the card deck Fir SHALL show the front card's page, heavily blurred and dimmed (more in dark appearance), so the deck takes on the site's colours, crossfading as another card comes to the front with no flash: the last picture stays under the next one until it has faded in, and no picture ever falls behind the material, not even as it leaves. Without a picture, in Grid, on another device's page and in locked Private the plain material SHALL show.

Rejected for now: the workspace colour across the whole deck, parked by the owner on 2026-12-15 for fear of noise when switching spaces; the backdrop follows the site, not the workspace.

#### Scenario: Swiping to another card
- **WHEN** the user swipes from a dark purple page's card to a white page's card
- **THEN** the background crossfades from a dark purple tint to a neutral one, with no jump

#### Scenario: Swiping to a card without a picture
- **WHEN** the user swipes from a light page's card to a blank new tab's card, in dark appearance
- **THEN** the background darkens evenly to the plain material, with no jump at the start or the end

#### Scenario: Back and forth in one drag
- **WHEN** the user drags to the next card and back before the background has settled
- **THEN** the background turns back from where it was, with no lighter or darker moment

### Requirement: The deck moves without rebuilding
A step of a deck swipe or a card lift SHALL redraw only the cards: the bars, the pins, the backdrop and the cards' menus SHALL be rebuilt only when their own content changes. Checking a new page picture and blurring it for the backdrop SHALL run off the main thread, and a picture whose check ends late SHALL never replace a newer one.

Rejected: the deck's position and the cards' frames as view state of the overview and the browser view, because each step rebuilt both whole; on the phone a 3-second swipe with nothing loading had 4-6 late frames, and 0-1 without it (2026-12-24).

Rejected: a lifted page's progress as view state of the browser view, because each step of the finger rebuilt the whole screen, and the bar with its glass went on being rebuilt after it had finished changing; that was the largest part of a slow lift's work (simulator, main thread per frame in the second half of a lift: 4.3 ms against 2.6 ms; not measured on a phone, 2026-12-29).

Rejected: the same change for the workspace slide, because on the phone it dropped more frames than before (6-9 against 2-3 in 3 seconds, 2026-12-24).

#### Scenario: Swiping through the deck
- **WHEN** the user swipes through cards on the phone
- **THEN** the cards follow at the display's full rate, and the backdrop changes only as another card comes to the front

### Requirement: Colours follow the workspace slide
A workspace's theme tint and Private's dark background SHALL be drawn behind all pages and crossfade with the switcher's slide, in light and dark appearance, instead of ending at a page's edge or switching when the slide settles. The selected workspace's pill SHALL be at most about three quarters of the switcher's width; a longer name SHALL end in an ellipsis.

Rejected: the tint drawn on each workspace's page, because it ended in a hard vertical edge mid-slide, and Private's colour scheme switching at the settle, because in light appearance its grey vanished at once (owner, 2026-12-19).

#### Scenario: Sliding from a workspace to Private
- **WHEN** the user drags the switcher slowly from a tinted workspace to Private
- **THEN** the tint fades and the background darkens in step with the finger, with no vertical edge

#### Scenario: Long workspace name
- **WHEN** the selected workspace is named "Default Workspace" on an iPhone 18 Pro
- **THEN** the pill stays inside the switcher's capsule and the name ends in an ellipsis

### Requirement: The address bar turns into the overview's bar
On an upright iPhone the page's bottom bar SHALL turn into the overview's bottom bar as the page shrinks, and back as it grows, as one bar. The address capsule SHALL narrow into the workspace switcher while the More button splits off its left end like a drop; the glass of back and forward SHALL become Settings, and without them Settings SHALL split off the capsule as well. The glass SHALL follow the page's position in both directions. The symbols and texts SHALL swap in about a quarter of a second at the point where letting go opens the overview, not in step with the finger; two texts SHALL never be readable at once. A + SHALL stay still, and the tabs count SHALL turn into +. Where the page's bar is at the top or its buttons are in the camera column, the page's bar SHALL fade instead.

Rejected: fading one bar over the other, because a page held part-way showed the address over the workspace's name and the arrow over the gear (owner, 2026-12-26). Rejected: content that follows the finger too, because a page held in the middle then showed an empty bar.

#### Scenario: Holding the page part-way
- **WHEN** the user drags the bar up slowly and holds the page part-way
- **THEN** the bar shows either the page's controls or the overview's, never both, on glass that is part-way between the two

#### Scenario: Called off
- **WHEN** the user drags the page up past the swap, then back down, and lets go
- **THEN** the drops flow back into the capsule, the address comes back, and the bar is as it was

#### Scenario: Opening a card
- **WHEN** the user taps a card
- **THEN** the overview's bar turns into the address bar while the page grows, with no jump as either bar takes over

#### Scenario: Tab without a back button
- **WHEN** the user goes to the overview from a page with nothing to go back to
- **THEN** both Settings and More split off the address capsule
