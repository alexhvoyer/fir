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
