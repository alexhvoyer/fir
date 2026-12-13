# security-and-privacy Specification

## Purpose
Fir's own code decides what a page, an add-on or a glance at the phone can reach. These rules keep the address bar honest, locks over everything, saved passwords in the right origin, private browsing out of sight, and data on disk protected. Every change to navigation, the address bar, locks, autofill, private tabs, external links or page data shown outside the app must keep them.

## Requirements

### Requirement: The address bar shows the committed page
The address a tab shows SHALL take a URL change at once only when it is same-origin with the shown page; a cross-origin address SHALL wait until its navigation commits. Connection details SHALL describe the committed address. Every path that starts a load SHALL record the requested address, so a tab whose load never commits still keeps its address.

Rejected: showing the web view's raw URL as it changes, because a page could show another site's address over its own content.

#### Scenario: Cross-origin load pending
- **WHEN** a page starts loading another origin that has not committed yet
- **THEN** the bar and the connection details keep showing the current page's address

#### Scenario: Restored tab fails to load
- **WHEN** a restored tab fails to load and the session is saved
- **THEN** the tab keeps its address

#### Scenario: A page's new window before its first commit
- **WHEN** a page opens a new window (a link with a blank target, as in Google's AI overview sources) and its page has not committed yet
- **THEN** the bar shows a spinner and "Loading…", not the address asked for and not the search prompt of a new tab

### Requirement: The app lock covers everything
When Lock Fir is on, Fir SHALL show its lock at launch and on every return, in its own window above all sheets and covers, and SHALL dismiss the keyboard before showing it. The cover SHALL appear at once when Fir leaves the foreground, so the app switcher never shows a page.

Rejected: the lock as a SwiftUI overlay on the browser, because it sat under sheets and an open Passwords sheet stayed usable behind a cancelled Face ID.

#### Scenario: Lock over an open sheet
- **WHEN** Lock Fir is on and the user returns to Fir with a sheet open
- **THEN** the lock shows over the sheet and nothing behind it responds

### Requirement: Turning a lock off needs the owner
Turning off Lock Fir or Lock Private Tabs SHALL require Face ID or the passcode, and the setting SHALL change only after the check passes. Turning on Lock Fir SHALL also check first, so the lock cannot shut the owner out.

#### Scenario: Cancelled check
- **WHEN** the user turns off Lock Private Tabs and cancels Face ID
- **THEN** the switch returns to on

### Requirement: Private tabs lock when left
With Lock Private Tabs on and private tabs open, Fir SHALL lock them when the user selects a regular tab, when the user leaves the Private space with no private tab in front, and when Fir goes to the background (unless Lock Fir already covers it). Locking SHALL close Reader, the page sheet, the share sheet, Intelligence Search, search and private glances, dismiss the keyboard, pause private media and end private camera and microphone capture.

#### Scenario: App goes to the background
- **WHEN** private tabs are open and Fir goes to the background
- **THEN** returning asks for Face ID before any private page shows, and the lock covers sheets

### Requirement: Private browsing is covered in the app switcher
Whenever a private tab is selected or the overview or search shows the Private space, Fir SHALL cover the screen with Private Browsing as soon as it leaves the foreground, because iOS keeps the app switcher's snapshot on disk.

#### Scenario: Overview on Private
- **WHEN** a regular tab is selected, the overview shows Private, and the user leaves Fir
- **THEN** the app switcher shows the Private Browsing cover, not the private cards

### Requirement: Other apps open only from the page, after asking
Only the main frame of a page SHALL hand a link to another app, and only after the user confirms in a dialog. A link from a subframe, or a window opened by a subframe, SHALL be cancelled. A tapped `tel` or `facetime` link SHALL skip Fir's dialog because iOS confirms calls itself; a scripted one SHALL still ask. `mailto` and `sms` links SHALL ask.

#### Scenario: App Store link
- **WHEN** the user taps a link to the App Store
- **THEN** Fir asks before opening it

#### Scenario: Mail link
- **WHEN** the user taps a `mailto` link
- **THEN** Fir asks before opening Mail

### Requirement: Autofill fills only the origin it was offered for
Fir SHALL offer and fill saved logins only in https frames, taking the origin from WebKit's frame information, never from the page. The fill SHALL check that the frame is still on that origin in the same JavaScript call that fills, because a frame keeps its identity when it navigates to another site. Autofill SHALL run in its own content world, so a page can neither call nor read it. Filling SHALL require Face ID or the passcode, and private tabs SHALL never save logins.

#### Scenario: Plain http sign-in page
- **WHEN** the user focuses a sign-in field on an http page
- **THEN** Fir offers no saved login and asks to save nothing

#### Scenario: Frame navigated away
- **WHEN** a frame changes origin between the offer and the fill
- **THEN** nothing is filled

### Requirement: One switch for Fir's own password offers
Settings > Passwords SHALL have Save and Fill Passwords at the top, on by default and shown even while the page is locked, since it reveals nothing. Off, Fir SHALL neither offer saved logins nor ask to save new ones, and an offer already showing SHALL go. Password sync and the keyboard's system Passwords key (other managers filling through iOS AutoFill) SHALL be unaffected. iOS gives an app no way to save into Apple Passwords for arbitrary sites, so Fir does not offer it.

Rejected: separate switches for saving and filling, because people using another manager want both off.
Rejected: Fir as an AutoFill credential provider for other apps, because it needs a separate extension and nobody asked for it.

#### Scenario: Another password manager
- **WHEN** Save and Fill Passwords is off and the user signs in on an https page
- **THEN** Fir neither offers a saved login nor asks to save one, and the keyboard's Passwords key still works

### Requirement: The Passwords page locks
Settings > Passwords SHALL ask for Face ID or the passcode each time it opens, and SHALL lock again and drop the loaded logins when Fir goes to the background.

#### Scenario: Return to an open Passwords page
- **WHEN** the Passwords page is open and Fir goes to the background and back
- **THEN** the page is locked again

### Requirement: HTTPS-Only
With HTTPS-Only on (the default), Fir SHALL load http addresses over https and ask before falling back to plain HTTP. A typed address without a scheme SHALL be built as http so the upgrade and its fallback run. Local addresses (localhost, `.local`, single-label names, private IPv4 ranges written as exactly four numbers, local IPv6) SHALL stay on HTTP. A form sent over http SHALL ask first and then send the original request, never resend it over https. A fallback allowed from a private tab or after a certificate failure SHALL last only for the session.

#### Scenario: Public name that looks like an address
- **WHEN** the user opens `10.1.2.3.example.com` over http
- **THEN** Fir upgrades it to https like any public site

#### Scenario: Site without https
- **WHEN** an upgraded site cannot be reached securely
- **THEN** Fir explains that the connection is not secure and loads over HTTP only if the user continues

### Requirement: Add-ons install only from addons.mozilla.org
Fir SHALL download add-on packages only over https from addons.mozilla.org, including the file address the store's API returns, because packages are not signature-checked. Unpacking SHALL reject absolute paths and `..` components, cap the total size, and require a stored entry's size to match the size it claims.

Rejected: installing from direct links on other hosts, because the package could not be verified.

#### Scenario: Package from another host
- **WHEN** the user enters an `.xpi` link on another host
- **THEN** Fir does not download it

### Requirement: Add-ons stay out of private tabs and denied sites
Private tabs SHALL get no extension controller, and add-ons SHALL never see them in tab lists or tab events. On a site an add-on is switched off for, the add-on SHALL get no address or title for the tab. An add-on popup SHALL get temporary access only to the current regular tab on a site it is allowed on; from Settings, on a private tab or on a denied site it SHALL get no tab.

#### Scenario: Popup on a denied site
- **WHEN** Dark Reader is off for a site and the user opens its popup there
- **THEN** the popup shows no address and its site button does nothing

### Requirement: Data at rest
The password database key SHALL be readable only on this device while it is unlocked, and keys saved by older builds SHALL move to that class. Fir's files SHALL use the "complete unless open" protection class, so saving still works while page audio plays with the phone locked. When Fir launches while the phone is locked and its saved session or archive cannot be read, it SHALL not save over them and SHALL restore them once data becomes available. Password and history stores SHALL retry an open that failed while locked.

Rejected: keeping the session file at a weaker protection class to make locked launches simpler, because the open tabs would then be readable while the phone is locked.

#### Scenario: Locked launch
- **WHEN** iOS launches Fir while the phone is locked and the session file is unreadable
- **THEN** Fir leaves the file untouched and restores the tabs after the phone is unlocked

### Requirement: Camera and microphone only for the tab in front
Only the tab in front SHALL get WebKit's camera and microphone prompt; hidden tabs, locked private tabs, link previews, glances and add-on pages SHALL be refused. A tab that goes out of sight, is closed, gets locked, or is in Fir when it goes to the background SHALL have its capture ended, not muted. A page's own popup SHALL keep its opener's call running.

Rejected: muting capture and resuming it on return, because the site would keep the device while Fir shows no sign of it.

#### Scenario: Tab switched away
- **WHEN** a site holds the microphone and the user switches to another tab
- **THEN** the site's microphone track ends
