# Spec Delta

## Purpose

The link sheet shows a live page over the current one, for a glance at a link from a preview or a link handed over by another app, and turns it into a tab only when the user asks.

## ADDED Requirements

### Requirement: A page in the link sheet is a full page
A page in the link sheet SHALL behave as a tab's page: content blocking, add-ons (regular pages only), password autofill, and links to other apps that ask first. It SHALL NOT appear in the deck while in the sheet.

#### Scenario: Ads blocked in the sheet
- **WHEN** a page with ads opens in the link sheet and blocking is on for that site
- **THEN** the ads are blocked as they would be in a tab

### Requirement: Opening the sheet's page as a tab
The header SHALL hold the address, a workspace button and an open-as-tab button, an arrow pointing up and right. The open-as-tab button, or pulling the sheet to its top, SHALL open the page in the target and close the sheet with any below it. A workspace target SHALL get the page as a new tab in front without reloading it.

Rejected: a plain upward arrow (read as "pull the sheet up"); a bottom bar with the actions (covered more of the page).

#### Scenario: Open as tab
- **WHEN** the user taps the open-as-tab button
- **THEN** the sheet closes and the page is the tab in front, in the target workspace, at the same scroll position and without a reload

#### Scenario: Pulled up
- **WHEN** the user pulls the link sheet to the top of the screen
- **THEN** the page becomes the tab in front, as with the open-as-tab button

### Requirement: Choosing where the page opens
With Zen workspaces, the workspace button SHALL show the target's emoji, or its first letter without one; a plain tap SHALL open an Open in menu listing every workspace by full name, the target checked. For a glance the menu SHALL start with This Tab. Choosing an item SHALL change the target only.

Rejected: the workspace icon in place of the arrow with a long-press menu, because the choice was hidden.

#### Scenario: Picking a workspace
- **WHEN** the user taps the workspace button and chooses Work
- **THEN** the button shows Work's emoji, the sheet stays open, and opening the page as a tab puts it in Work

#### Scenario: This Tab
- **WHEN** in a glance the user chooses This Tab and taps the open-as-tab button
- **THEN** the tab the glance came from shows the page, and no tab is added

#### Scenario: No Zen workspaces
- **WHEN** the user is not signed in to sync
- **THEN** a glance's menu offers This Tab only, and a link from another app shows no workspace button

### Requirement: Dismissing the link sheet
Swiping the link sheet down SHALL close it and drop its page without adding a tab. The page SHALL stay in history unless it was private.

#### Scenario: Swiped down
- **WHEN** the user swipes the link sheet down
- **THEN** the sheet closes, the deck has the same tabs as before, and the page is in history

### Requirement: Glances stack
Tapping a link preview's page SHALL open it in the link sheet over the current page, as a glance, its target defaulting to the workspace of the tab it came from. A link previewed and tapped inside a glance SHALL open a glance over it; at most five SHALL be open, a new one taking the fifth one's place. A covered glance SHALL pause its media.

#### Scenario: Glance over a glance
- **WHEN** the user taps a link preview inside a glance
- **THEN** a second glance opens over the first, and the first's video pauses

### Requirement: Private glances stay private
A glance from a private tab SHALL load with the private website data, show no workspace button, and its open-as-tab button SHALL open a private tab. Locking private tabs SHALL close private glances.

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
