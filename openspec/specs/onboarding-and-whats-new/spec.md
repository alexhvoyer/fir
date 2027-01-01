# onboarding-and-whats-new Specification

## Purpose
Onboarding introduces Fir once, on the first launch: what it is, Zen and Firefox sync, the tab gestures nothing on screen explains, and a few choices worth making up front. What's New shows a short list of changes once after a major update. Both are lively but never stand between the user and the browser.

## Requirements

### Requirement: Onboarding shown once to new installs
Fir SHALL show onboarding as a full-screen cover on the first launch of a fresh install, and SHALL skip it for installs that already have tabs with pages from before onboarding existed. Settings > About SHALL offer Show Onboarding to see it again.

#### Scenario: Fresh install
- **WHEN** Fir launches for the first time with no saved pages
- **THEN** onboarding covers the browser until the user taps Skip or Start Browsing

#### Scenario: Older install updated
- **WHEN** Fir launches with saved tabs that have pages and onboarding was never finished
- **THEN** onboarding is marked done and the browser opens directly

#### Scenario: Shown again from Settings
- **WHEN** the user taps Show Onboarding in Settings > About
- **THEN** Settings closes and onboarding shows again

### Requirement: Onboarding pages
Onboarding SHALL show, in order: Welcome, sync ("Your tabs, everywhere"), gestures ("Swipe through tabs"), Intelligence Search (only where the device supports it), New tabs, Your tabs (tab overview), and Make it yours (settings). The sync page SHALL name both Zen and Firefox, so people without Zen know a Mozilla account from Firefox works, and SHALL carry the "independent app, not affiliated with Zen or Mozilla" line. A page too tall for the screen SHALL scroll. With Reduce Motion the Intelligence Search page SHALL show its finished answer.

#### Scenario: Signing in from the sync page
- **WHEN** the user signs in with Mozilla from the sync page
- **THEN** the page shows the account as signed in and onboarding moves on to the gestures page by itself

#### Scenario: Device without Intelligence Search
- **WHEN** the device cannot run Intelligence Search
- **THEN** that page is left out and the dots show six pages

#### Scenario: Choices stick
- **WHEN** the user picks a style on New tabs or a layout on Your tabs, or changes a setting on Make it yours
- **THEN** the same setting in Settings shows that choice after Start Browsing

### Requirement: Short animations that never block
Every onboarding animation SHALL last about a second or less, or loop in the background. Continue and Skip MUST work from the first frame; nothing waits for an animation to end, and pages never advance on their own. With Reduce Motion on, art SHALL show its end state without moving.

Rejected: a splash that has to finish, staged reveals that hold buttons back, and auto-advancing pages, because someone impatient to start browsing would be annoyed by a long intro.

#### Scenario: Skipping at once
- **WHEN** the user taps Skip while the welcome sprig is still growing
- **THEN** onboarding closes immediately

#### Scenario: Reduce Motion
- **WHEN** Reduce Motion is on
- **THEN** the sprig shows fully grown, the background and orbit stand still, the gesture demo does not play itself, and art does not move with the page swipe

### Requirement: Onboarding art
Each page SHALL sit on a slowly moving mesh gradient in that page's colours, crossfading as pages change. The welcome page SHALL draw the sprig logo growing from its stem out; a tap on it SHALL send a ripple along the needles and sway it, with a light haptic. The sync page SHALL show site tiles circling the sprig with workspace chips (Work, Reading, Essentials) on a material background.

Rejected: glass effect on the workspace chips, because the glass rendered far larger than the label.

#### Scenario: Welcome page
- **WHEN** the welcome page appears
- **THEN** the sprig grows from the stem out in under a second
- **WHEN** the user taps the sprig
- **THEN** a ripple runs along the needles, the sprig sways, and a light haptic plays

### Requirement: Art moves ahead of its page
When the user swipes between pages, each page's art SHALL move outward, ahead of its page and off the screen edge, by about a third of the page's shift. Pages SHALL NOT be clipped.

Rejected: art trailing its page, because it pushed the art into the neighbouring page, and clipping the pages to hide that left hard vertical cuts through the art.

#### Scenario: Swiping to the next page
- **WHEN** the user drags from one page to the next
- **THEN** the leaving page's art slides out faster than its page, and no art is cut by a vertical edge

### Requirement: Gesture demo
The gestures page SHALL show a small phone the user can swipe: sideways on its bar to switch tabs, up to see them all, and a tap on a card to open it. Left alone, it SHALL play the gestures itself with a finger dot; once touched, it SHALL stop playing for good. Swiping the demo MUST NOT turn the onboarding page. A swipe the system takes away SHALL put the card back.

#### Scenario: Taking over the demo
- **WHEN** the user swipes the demo phone sideways
- **THEN** the demo switches its tab, the autoplay and finger dot stop, and onboarding stays on the gestures page

### Requirement: New tab and tab overview choices
The New tabs and Your tabs pages SHALL each show two phone sketches to pick from, with the choice ticked. The chosen sketch SHALL play out its mode: the search sheet rises, the start page's tiles pop, the deck's cards fan out, or the grid's tiles pop. Both sketches SHALL animate in both directions on every change, and the tick on the choice just left SHALL clear at once.

#### Scenario: Switching the new tab style
- **WHEN** the user taps Start Page after Search Sheet on the New tabs page
- **THEN** the search sheet sketch shrinks and its sheet drops, the start page sketch grows with its tiles popping, and the tick moves at once

### Requirement: Settings page in onboarding
Make it yours SHALL offer Search Engine, Search Suggestions, Tabs Button, Block Ads & Trackers and What's New After Updates, as the same settings in Settings. Its rows SHALL sit on rounded cards with even side insets inside a scroll view.

Rejected: a SwiftUI Form, because inside the paged view its margins came out lopsided on a phone, flush with the left edge.

#### Scenario: Tabs Button set during onboarding
- **WHEN** the user picks New Tab as the Tabs Button and taps Start Browsing
- **THEN** the bar shows + in place of the tab count

### Requirement: What's New after major updates
Fir SHALL show the What's New sheet once at launch when its list number is higher than the last one seen, onboarding is done, and What's New After Updates is on. The list SHALL have its own number, raised by hand only when an update has something to tell, so most builds pass quietly. Settings > About > What's New SHALL reopen the current list at any time.

Rejected: tying the sheet to the build number, because the owner wants it only at major updates.

#### Scenario: Update with a new list
- **WHEN** Fir launches after an update whose list number is above the stored one
- **THEN** the What's New sheet shows once, and the next launch does not show it

#### Scenario: Update without news
- **WHEN** Fir launches after an update that did not raise the list number
- **THEN** no sheet shows

#### Scenario: Fresh install
- **WHEN** a new install finishes or skips onboarding
- **THEN** the current list is marked seen and What's New does not show

### Requirement: What's New setting
What's New After Updates SHALL default to on, with toggles on the onboarding settings page and in Settings > General. Changing the toggle SHALL mark the current list seen, so turning it back on waits for the next list.

#### Scenario: Turned off and on again
- **WHEN** the user turns the toggle off and then on again
- **THEN** the current list does not show at the next launch; the next raised list does

### Requirement: What's New does not collide with launch sheets
While the What's New sheet is showing or still leaving, Fir SHALL hold back the blank-tab search sheet and any requested new-tab search, and SHALL show them once the What's New sheet is fully gone.

#### Scenario: Blank tab at launch with a new list
- **WHEN** Fir launches on a blank tab in search sheet mode and What's New is due
- **THEN** What's New shows first, and the search sheet opens after it is dismissed
