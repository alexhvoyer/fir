# web-content Specification

## Purpose
How Fir hosts web pages in WKWebView so they look and behave as they do in Safari: page zoom, viewport units under the glass bar, the user agent sites see, history swipes, fixed headers during scrolling, and how background tabs are kept cheap. Several of these follow from WebKit limits and from approaches that were tried and dropped.

## Requirements

### Requirement: Per-site page zoom through the viewport tag
Fir SHALL offer a Page Zoom stepper in the page sheet (50% to 300% in 10% steps), stored per site, that scales the whole page evenly as Safari does, by rewriting the page's viewport meta tag to a wider layout width with a matching initial and minimum scale. The page's other viewport keys (such as user-scalable) SHALL be kept, and 100% SHALL restore the page's own tag.

Rejected: `WKWebView.pageZoom`, because on iOS it is CSS zoom that keeps the layout width (blank strip, no effect or content spilling off screen, scroll jitter).
Rejected: `-webkit-text-size-adjust` (text-only zoom), because on a real iPhone it shrinks em- and %-sized text again at every nesting level; the simulator does not show this, so zoom changes need a phone check.
Rejected: the private `_viewScale` that Safari uses, because of App Store risk.

#### Scenario: Zoom out keeps the full width
- **WHEN** the user sets Page Zoom to 70% on google.com search results
- **THEN** the whole page shrinks evenly and still fills the screen width, with no tiny or invisible titles on a phone

#### Scenario: Zoom in reflows
- **WHEN** the user sets Page Zoom to 130%
- **THEN** the page lays out narrower and has no sideways scroll

#### Scenario: Zoom persists and follows the site
- **WHEN** the zoom is changed on one tab of a site
- **THEN** every open tab of that site applies it, and it stays after reload, relaunch and rotation

#### Scenario: Pages that rewrite their tag
- **WHEN** a page has no viewport tag (desktop layout) or rewrites its tag after load
- **THEN** the zoom is applied to the page's current tag and stays in effect

#### Scenario: Private tabs
- **WHEN** the zoom is changed in a private tab
- **THEN** it applies to private tabs of that site only and is never saved

### Requirement: Small and large viewport units match Safari
Fir SHALL set the web view's minimum and maximum viewport insets to the bar's collapsed and expanded heights, so `svh` and `lvh` exclude the bar as in Safari. `100vh` SHALL remain the full web view height: WebKit's public API gives no way to change it, and the web view spans the whole screen so the page shows under the glass bar.

Rejected without an owner decision: Safari's private layout-parameters override (App Store risk) and shrinking the web view so `100vh` excludes the bar (the page would no longer show under the bar).

#### Scenario: svh and lvh exclude the bar
- **WHEN** a page prints `100svh` and `100lvh`
- **THEN** both are less than the screen height, as in Safari, and a site menu sized in `svh` stays reachable above the bar

#### Scenario: vh stays full height
- **WHEN** a page prints `100vh`
- **THEN** it equals the full web view height

### Requirement: Edge-shaped user agent with a Fir token
Fir SHALL extend WebKit's user agent for tabs, link previews and Intelligence Search pages with `Version/<iOS version> Fir/<app version> Mobile/15E148 Safari/604.1`, shaped like Edge on iOS with a brand token between `Version/` and `Mobile/`. Request Desktop Site SHALL use a Mac Safari string that keeps the `Fir/` token and drops `Mobile`.

Rejected: WebKit's default user agent, because without `Safari/` sites such as x.com treat Fir as an in-app web view and bounce to Safari.
Rejected: a user agent identical to Safari's, because x.com then checks for Safari's page globals, finds none and still bounces; faking those globals is also ruled out.

#### Scenario: x.com loads in Fir
- **WHEN** the user opens x.com logged out
- **THEN** the page loads in the tab without offering to open another app

#### Scenario: Desktop site
- **WHEN** Request Desktop Site is on for a site
- **THEN** the site gets the Mac user agent and the desktop layout

### Requirement: WebKit's own back and forward swipe
Fir SHALL keep WebKit's back/forward edge swipe (`allowsBackForwardNavigationGestures`). Behind the moving page Fir SHALL show the page's under-page background colour, not a fixed white. An optional experimental setting, Swipe Anywhere to Navigate (off by default), MAY add a sideways swipe away from the screen edges; it SHALL leave WebKit's edge swipe as it is.

Rejected: replacing the edge swipe with Fir's own gesture to stop a hard flick overshooting, because Safari overshoots the same way; the owner called it a hack.

#### Scenario: Edge swipe navigates
- **WHEN** the user swipes from the left or right screen edge on a page with history
- **THEN** WebKit's gesture moves back or forward

#### Scenario: Gap colour follows the page
- **WHEN** a swipe moves the page and exposes the area beside it
- **THEN** that area shows the page's own background colour, with no white corner

### Requirement: Fixed headers survive a flick to the top
While the user scrolls or the page decelerates, Fir SHALL apply a growing bottom obscured inset at once rather than easing it, and SHALL let finger and fling scrolls through the short guard that follows a bar collapse or expand. Otherwise WebKit drops fixed headers during the top bounce when the bottom inset is not yet full; this shows only on a phone.

Rejected: keeping the bottom obscured inset at full height permanently, because fixed footers would float above the collapsed pill.

#### Scenario: Flick to top after collapse
- **WHEN** the bar has just settled collapsed and the user flicks a page with a fixed header (dtf.ru) to the top
- **THEN** the bar expands while the page moves and the header stays visible through the bounce

### Requirement: Hidden tabs leave the window after a minute
Fir SHALL remove a non-selected tab's web view from the window 60 seconds after it was hidden, keeping the page loaded, because WebKit counts a hidden web view still in a window as visible (full-speed timers, and every return to the app waits on it). A page playing media (muted autoplay included) and the selected page behind the tab overview SHALL stay attached.

Rejected: detaching every hidden tab at once, because quick back-and-forth would pay reloads and repaints. Rejected: keeping only swipe neighbours attached.

#### Scenario: Background tab becomes hidden
- **WHEN** a tab has been out of sight for over a minute
- **THEN** its page reports `document.visibilityState` as `hidden`, and returning to it shows it without a reload or white flash

#### Scenario: Audio keeps playing
- **WHEN** a tab playing audio has been out of sight for over a minute
- **THEN** the audio keeps playing

### Requirement: Restored tabs create their web view on first use
Tabs restored at launch and tabs standing in for Zen folder tabs SHALL create their web view and load their page only when first used, showing their saved snapshot until then. New, popup and private tabs SHALL create theirs at once. Code that visits every tab SHALL NOT create web views for tabs that have none.

#### Scenario: Cold launch
- **WHEN** Fir launches with many saved tabs
- **THEN** only the selected tab gets a web view, and its page shows its snapshot, then goes live with no white flash

#### Scenario: Page selected behind the overview
- **WHEN** a different tab becomes selected while the tab overview covers the page (for example after closing the selected tab)
- **THEN** its page is shown a moment later rather than during the overview's animation, or at once when it is opened

### Requirement: Pull-down actions on a page
Pulling a page down from its top SHALL move the whole page down, fixed headers included, and reveal a row of three actions in the strip it opens above the page, left to right: New Tab, Reload and Close Tab. Moving the finger sideways while the page is pulled SHALL pick an action; a straight pull picks Reload. Letting go past the pull threshold SHALL perform the picked action; nothing SHALL happen earlier.

#### Scenario: Straight pull reloads
- **WHEN** the user pulls the page down past the threshold and lets go without moving sideways
- **THEN** the Reload button pops, its arrow turns once, the page reloads and starts to return within half a second

#### Scenario: New Tab leaves no row behind
- **WHEN** the user picks New Tab and lets go
- **THEN** the New Tab button pops, the page returns and the row leaves before the new tab shows

#### Scenario: Closed page flies up
- **WHEN** the user picks Close Tab and lets go
- **THEN** the neighbour shows at once and the closed page flies up and fades, as a card swiped up in the tab overview

#### Scenario: Pull called off
- **WHEN** the user pulls the page down, then pushes it back up before the threshold and lets go
- **THEN** nothing happens and the page is as it was

#### Scenario: Pick changes
- **WHEN** the finger moves from Reload to Close Tab and back while the page is pulled
- **THEN** the pick moves with the finger, with one haptic tick per change unless Haptics is off

#### Scenario: The row shows when letting go will act
- **WHEN** the user pulls the page down past the threshold
- **THEN** a glass capsule appears under the picked button, with one firmer haptic tap unless Haptics is off; before the threshold the pick is only a bolder symbol, and pushing the page back above the threshold takes the capsule away

#### Scenario: Scrolling to the top is not a pull
- **WHEN** a flick ends in the top bounce with no finger on the page
- **THEN** no row appears and no action runs

### Requirement: Pull-down actions match the bar and menu
New Tab and Close Tab picked by a pull SHALL do what the bar's New Tab button and the tabs menu's Close Tab do, including the private-tab and default-workspace rules. On a Zen folder's tab the third action SHALL show Unload Tab and unload it, as the menu does.

#### Scenario: New tab by pulling left
- **WHEN** the user pulls the page down, moves the finger left until New Tab grows and lets go
- **THEN** a new tab opens exactly as from the bar's New Tab button

#### Scenario: Close tab by pulling right
- **WHEN** the user pulls the page down, moves the finger right until Close Tab grows and lets go
- **THEN** the tab closes as from the tabs menu, and its neighbour shows

#### Scenario: Private page
- **WHEN** the user picks New Tab on a private page
- **THEN** a private tab opens, as from the bar's New Tab button there

#### Scenario: Zen folder tab
- **WHEN** the user pulls a Zen folder's tab down and picks the third action
- **THEN** the action shows Unload Tab and the tab unloads, its card staying in the folder

### Requirement: Pull-Down Actions setting
Settings > Tabs SHALL offer a Pull-Down Actions switch, on by default. With it off, a pull SHALL only reload, with the system pull-to-refresh spinner. Changing it SHALL apply to open tabs at once.

#### Scenario: Turned off
- **WHEN** the user turns Pull-Down Actions off and pulls a page down
- **THEN** the system spinner appears and the page reloads, with no row

### Requirement: A page makes room for the keyboard
While a field in the page or find on page holds the keyboard, Fir SHALL let the page scroll until its end is above what the keyboard covers, and SHALL take that room back when the keyboard leaves. The room SHALL go only into the scroll view's inset. A keyboard raised by Fir's own search or sheets, and an iPad keyboard floating over the page, SHALL leave the page as it is.

Rejected: adding the keyboard to the obscured insets, because it lifts fixed footers.

#### Scenario: Field at the end of a page as tall as the screen
- **WHEN** the user taps the question field at the bottom of a chat page
- **THEN** the field comes up above the keyboard, and the page returns to its place when the keyboard closes

#### Scenario: Match at the end of a page
- **WHEN** find on page finds text in the last lines of a page
- **THEN** the match is visible above the find bar and the keyboard

#### Scenario: Fir's own search
- **WHEN** the user opens Fir's search over a page
- **THEN** the page does not scroll

### Requirement: Back and Forward survive a relaunch
A regular tab SHALL keep its Back and Forward list when Fir is relaunched, also through several relaunches without being opened. When the saved list cannot be read, or its current page is not the tab's address, Fir SHALL load the tab's address. The restored page SHALL be loaded afresh, not left as WebKit's cached copy.

#### Scenario: Back the next day
- **WHEN** the user makes three searches in one tab, iOS ends Fir overnight, and the user opens Fir and taps Back
- **THEN** the tab goes back to the second search, and then to the first

#### Scenario: Tab not opened for a while
- **WHEN** Fir is relaunched twice and a background tab is opened only after the second launch
- **THEN** its Back still leads to the pages it had

#### Scenario: Launch without a network
- **WHEN** a restored tab cannot load its page and the user taps Try Again once the network is back
- **THEN** the page loads with the Back and Forward it had

#### Scenario: News page the next day
- **WHEN** a tab was left on a news site's front page and is opened after a relaunch the next day
- **THEN** it shows today's page, not yesterday's copy

### Requirement: Page translation covers long text
Translate Page SHALL translate a long block of text whole, in parts split after sentences, and SHALL replace it only once all its parts are in.

#### Scenario: Long paragraph
- **WHEN** the user translates a page whose paragraph is longer than one request allows
- **THEN** the whole paragraph is translated
