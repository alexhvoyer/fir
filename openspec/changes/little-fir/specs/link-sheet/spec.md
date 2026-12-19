# Spec Delta

## Purpose

The link sheet shows a live page over the current one, for a glance at a long-pressed link or a link handed over by another app, and turns it into a tab only when the user asks.

## ADDED Requirements

### Requirement: A page in the link sheet is a full page
A page in the link sheet SHALL behave as a tab's page: content blocking, add-ons (regular pages only), password autofill, and links to other apps that ask first. It SHALL NOT appear in the deck while in the sheet. Add-ons SHALL know it as a tab from the moment it opens: their scripts run on it, and Dark Reader, getting no answer for an unknown tab, left the page in its dark waiting style.

#### Scenario: Dark Reader in the sheet
- **WHEN** Dark Reader is on and switched off for a site, and a link to that site opens in the sheet
- **THEN** the page shows in its own colours, as it does in a tab

#### Scenario: Ads blocked in the sheet
- **WHEN** a page with ads opens in the link sheet and blocking is on for that site
- **THEN** the ads are blocked as they would be in a tab

### Requirement: Opening the sheet's page as a tab
The header SHALL hold the address, a workspace button (with Zen workspaces only), an actions button and an open-as-tab button, an arrow pointing up and right. The open-as-tab button, or pulling the sheet to its top, SHALL open the page in the target and close the sheet with any below it. A workspace target SHALL get the page as a new tab in front without reloading it.

Rejected: a plain upward arrow (read as "pull the sheet up"); a bottom bar with the actions (covered more of the page).

#### Scenario: Open as tab
- **WHEN** the user taps the open-as-tab button
- **THEN** the sheet closes and the page is the tab in front, in the target workspace, at the same scroll position and without a reload

#### Scenario: Pulled up
- **WHEN** the user pulls the link sheet to the top of the screen
- **THEN** the page becomes the tab in front, as with the open-as-tab button

#### Scenario: Sheet unfolds into the tab
- **WHEN** on iPhone the user taps the open-as-tab button for a workspace tab
- **THEN** the sheet rises to the top, its header folds away, the live page fills it, and it hands over to the tab with no black frame and no blurred tab between; with Reduce Motion it hands over without the fold

#### Scenario: Pulled to the top hands over at once
- **WHEN** the user pulls the sheet to the top
- **THEN** the page becomes the tab as soon as the sheet settles there, with no fold and no pause on the full sheet

Rejected: folding the header after a pull, and waiting for the sheet to leave before the hand-over moves; together they held the full sheet on screen for about a second (owner, 2026-12-19).

### Requirement: The sheet's page blends into its header
Until the page in the sheet first commits, the sheet SHALL show its own glass with a spinner while loading, never WebKit's blank white page; the page SHALL fade in at the commit. Once the page commits, the header SHALL be filled with the colour along the page's top edge, sampled again when a scroll comes to rest, falling back to the theme-color or page background; its controls SHALL follow that fill's lightness. The fill SHALL run a little over the page's top edge.

Rejected: the header as plain glass over a coloured page, which read as a band apart from it; the theme-color or page background alone, which often differ from the page's own top bar; a fade at the page's foot, whose start could not be seen on a dark page (owner, 2026-12-19). A mask on the live page dropped frames while the sheet moved.

#### Scenario: Slow page in the sheet
- **WHEN** a glance opens a page that takes seconds to answer
- **THEN** the sheet shows its glass and a spinner, and the page fades in when it commits

#### Scenario: Dark page header
- **WHEN** the page in the sheet has a dark band at its top
- **THEN** the header takes the band's colour with light controls, and no line shows between them

#### Scenario: Scrolled past the band
- **WHEN** the user scrolls the band away and the page comes to rest
- **THEN** the header takes the colour now at the page's top

### Requirement: Choosing where the page opens
Only with Zen workspaces, the workspace button SHALL show the target's emoji, or its first letter without one; a plain tap SHALL open an Open in menu listing every workspace by full name, the target checked. For a glance the menu SHALL start with This Tab. Choosing an item SHALL change the target only.

Rejected: the workspace icon in place of the arrow with a long-press menu, because the choice was hidden.

#### Scenario: Picking a workspace
- **WHEN** the user taps the workspace button and chooses Work
- **THEN** the button shows Work's emoji, the sheet stays open, and opening the page as a tab puts it in Work

#### Scenario: This Tab
- **WHEN** in a glance the user chooses This Tab and taps the open-as-tab button
- **THEN** the tab the glance came from shows the page, and no tab is added

#### Scenario: No Zen workspaces
- **WHEN** the user is not signed in to sync
- **THEN** the header shows no workspace button, and a glance's actions menu offers Open in This Tab

### Requirement: Link actions in the sheet
The actions button SHALL open a menu with Open in New Tab (in the background, in the page's workspace), Open in Private Tab (regular pages only), Copy Link and Share, for the committed page or, before it commits, the pressed link.

Rejected: the actions inside the workspace menu, because "New Tab" as a target sat next to "Open in New Tab" as an action. Add to Reading List was dropped: it wrote to Safari's list.

#### Scenario: Open in New Tab
- **WHEN** the user picks Open in New Tab from the actions menu
- **THEN** a tab with the page is added behind, and the sheet stays open

### Requirement: Save Image for a linked image
When the user presses an image inside a link in the page's main frame, the actions menu SHALL offer Save Image, which saves that https or inline image to Photos with add-only access. Text links SHALL NOT offer it, and it SHALL go once the glance moves to another page. The image SHALL be fetched with no disk cache, with cookies only for the page's own site and an origin-only Referer, so a private glance leaves no copy outside Photos.

#### Scenario: Linked image
- **WHEN** the user long-presses a linked picture and picks Save Image
- **THEN** iOS asks once for add-only access, and the picture as the page shows it is in Photos

#### Scenario: Text link
- **WHEN** the user long-presses a text link and opens the actions menu
- **THEN** there is no Save Image

### Requirement: This Tab without a workspace button
Without a workspace button, a glance's actions menu SHALL start with Open in This Tab, which loads the page into the tab it came from at once.

#### Scenario: Open in This Tab without Zen
- **WHEN** without Zen the user picks Open in This Tab in a glance
- **THEN** the sheet closes, the tab it came from shows the page, and no tab is added

### Requirement: Dismissing the link sheet
Swiping the link sheet down SHALL close it and drop its page without adding a tab. The page SHALL stay in history unless it was private.

#### Scenario: Swiped down
- **WHEN** the user swipes the link sheet down
- **THEN** the sheet closes, the deck has the same tabs as before, and the page is in history

### Requirement: Glances stack
A long press on a link SHALL open it in the link sheet over the current page at once, as a glance, with no preview or menu, its target defaulting to the workspace of the tab it came from. A plain tap SHALL still follow the link. A long press on a link inside a glance SHALL open a glance over it; at most five SHALL be open, a new one taking the fifth one's place. A covered glance SHALL pause its media.

#### Scenario: Glance over a glance
- **WHEN** the user long-presses a link inside a glance
- **THEN** a second glance opens over the first, and the first's video pauses

#### Scenario: Plain tap
- **WHEN** the user taps a link without holding
- **THEN** the tab follows the link and no sheet opens

### Requirement: Dragging a link on iPad
On iPad, a held link SHALL open its glance only when the finger lifts within a few points of where it went down; a link dragged away SHALL open nothing. On iPhone the glance SHALL open as soon as the hold is recognised.

#### Scenario: Link dragged on iPad
- **WHEN** on iPad the user holds a link and drags it away
- **THEN** no sheet opens and the tab stays on its page

#### Scenario: Long press on iPad
- **WHEN** on iPad the user holds a link and lifts the finger without moving
- **THEN** the glance opens as the finger lifts

### Requirement: A held link shows the sheet coming
On iPhone, a still hold on a web link in the tab in front SHALL bring up the link sheet itself, empty, at a low peek; once it has risen, the long press SHALL grow that same sheet into the glance. If the long press comes before any peek started, a short peek SHALL rise first, so the sheet never springs up at once. A hold that lifts, moves or turns out not to be on a link SHALL drop the peek. The peek SHALL come about 0.4 s after the finger lands, when Safari's link preview comes; a finger lifted sooner opens the link as a tap. The system asks for the link's menu about 0.18 s in, and acting on that ask made the sheet come at once (owner, 2026-12-19). The page SHALL NOT load before the long press opens the glance.

#### Scenario: Hold to open
- **WHEN** on iPhone the user holds a link still
- **THEN** the sheet peeks up from the bottom edge, then rises smoothly into the glance, the dimming growing with it, with no second sheet sliding over it

#### Scenario: Hold called off
- **WHEN** on iPhone the user holds a link briefly and lifts before the long press, lifts while the sheet still peeks, or starts scrolling
- **THEN** the peeking sheet slides back down and no page loads

On a phone the hold's own peek did not show and the sheet opened at once, unlike the simulator; the cause is not known, so the late peek covers it (owner, 2026-12-19).

Rejected: a peek drawn apart from the sheet, which the real sheet then slid up over and read as a second sheet (owner, 2026-12-19); loading the link during the hold, so the sheet would open with the page ready; a hold the user then calls off would already have sent the request.

Rejected: a preview with a menu, the glance opening on a tap on the preview (two steps for the common case).

### Requirement: A long-pressed link is a visit
A regular glance SHALL record its page in history once it loads, as a tab does, even if the sheet is swiped away at once. This replaces the earlier rule that a peeked preview left no trace.

#### Scenario: Long press and swipe away
- **WHEN** the user long-presses a link in a regular tab and swipes the sheet down
- **THEN** the page is in history

### Requirement: Private glances stay private
A glance from a private tab SHALL load with the private website data, show no workspace button and no Open in Private Tab, and its open-as-tab button and Open in New Tab SHALL open private tabs. It SHALL leave no history. Locking private tabs SHALL close private glances. Save Image SHALL work in private glances: a picture the user saves to Photos is, like a download, an export the user asked for (owner's choice 2026-12-18).

#### Scenario: Glance in a private tab
- **WHEN** the user glances at a link in a private tab and taps the open-as-tab button
- **THEN** the page opens as a private tab, and it is not in history

### Requirement: The link sheet keeps the security rules
The sheet's address SHALL follow the committed-page rule of the address bar. The app lock SHALL cover the link sheet. Pages in the sheet SHALL be refused the camera and microphone.

#### Scenario: Locked return
- **WHEN** Lock Fir is on and the user returns to Fir with the link sheet up
- **THEN** the lock shows over the sheet and the sheet does not respond behind it

#### Scenario: Redirect before commit
- **WHEN** the page in the sheet starts loading another origin that has not committed yet
- **THEN** the sheet's address keeps showing the committed page
