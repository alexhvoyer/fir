# security-and-privacy Specification

## Purpose
Fir's own code decides what a page, an add-on or a glance at the phone can reach. These rules keep the address bar honest, locks over everything, saved passwords in the right origin, private browsing out of sight, and data on disk protected. Every change to navigation, the address bar, locks, autofill, private tabs, external links or page data shown outside the app must keep them.

## Requirements

### Requirement: The address bar shows the committed page
The address a tab shows SHALL take a URL change at once only when it is same-origin with the shown page; a cross-origin address SHALL wait until its navigation commits. Connection details SHALL describe the committed address. Every path that starts a load SHALL record the requested address, so a tab whose load never commits still keeps its address. At a commit Fir SHALL take the address from the back-forward list's current item, because the web view already names the next load if the page asked for one. A host too long for the bar SHALL lose its beginning, never the end that names the owner. A page with no host SHALL be named by the site that made it (`blob:`) or by its scheme. An address typed over a window a page opened and has not filled SHALL open in a tab of its own.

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

#### Scenario: Long host
- **WHEN** the page is on a host too long for the bar
- **THEN** the bar cuts the start of the host and shows its end

### Requirement: The app lock covers everything
When Lock Fir is on, Fir SHALL show its lock at launch and on every return, in its own window above all sheets and covers, and SHALL dismiss the keyboard before showing it. The cover SHALL appear at once when Fir leaves the foreground, so the app switcher never shows a page. While a lock is up, VoiceOver SHALL reach nothing behind it. A launch before the first unlock of the phone SHALL lock Fir once it can read whether Lock Fir is on.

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
With Lock Private Tabs on and private tabs open, Fir SHALL lock them whenever a regular tab comes in front of a private one, by any route, when the user leaves the Private space with no private tab in front, and when Fir goes to the background (unless Lock Fir already covers it). Locking SHALL close Reader, the page sheet, the share sheet, Intelligence Search, search and private glances, dismiss the keyboard, pause private media, end its full-screen and picture in picture video, and end private camera and microphone capture. Reader SHALL never open over the private lock. A private tab closed while Fir had its private tabs unlocked SHALL NOT come back through Undo once Fir has been left.

#### Scenario: App goes to the background
- **WHEN** private tabs are open and Fir goes to the background
- **THEN** returning asks for Face ID before any private page shows, and the lock covers sheets

### Requirement: Private browsing is covered in the app switcher
Whenever a private tab is selected or the overview or search shows the Private space, Fir SHALL cover the screen with Private Browsing as soon as it leaves the foreground, because iOS keeps the app switcher's snapshot on disk. The cover SHALL stay until Fir is in front again, and SHALL be opaque without its blur: iOS saves that snapshot without it, and the page could be read through the material.

#### Scenario: Overview on Private
- **WHEN** a regular tab is selected, the overview shows Private, and the user leaves Fir
- **THEN** the app switcher shows the Private Browsing cover, not the private cards

### Requirement: Other apps open only from the page, as the user answered
Only the main frame of a page SHALL hand a link to another app. A link from a subframe, or a window opened by a subframe, SHALL be cancelled whatever was saved, and so SHALL links with Fir's own or an add-on's scheme. Only a tab that may show dialogs SHALL open an app, and only while Fir is active and unlocked.

With no saved answer Fir SHALL ask, naming the link's scheme and the site (for a new window, the site that opened it), and offer Open Once, Always Open, Never Open and Cancel. Always Open and Never Open SHALL be saved for that scheme only; Open Once and Cancel SHALL save nothing. Always Open SHALL be saved only if an app did open. A saved answer SHALL apply to tapped links and to scripts alike, including an add-on's userscript.

A tapped `tel` or `facetime` link SHALL skip Fir's dialog because iOS confirms calls itself; a scripted one SHALL ask with Cancel and Open. Call links SHALL never be remembered. `mailto` and `sms` links SHALL follow the general rule.

Rejected: one switch that opens every app without asking, because any page could then open any app, which is the hole the question closed.
Rejected: an answer per site, because the user would answer again on every site for the same app.
Rejected: naming the app in the question, because iOS does not tell an app which one handles a scheme.

#### Scenario: First link of a kind
- **WHEN** the user taps a `reddit` link on a page and nothing is saved for it
- **THEN** Fir asks, naming `reddit` and the site, with Open Once, Always Open, Never Open and Cancel

#### Scenario: Always Open
- **WHEN** the user has chosen Always Open for `reddit` and taps a `reddit` link on another site
- **THEN** the app opens without a question, and a link with any other scheme still asks

#### Scenario: Never Open
- **WHEN** the user has chosen Never Open for `reddit` and a page opens a `reddit` link
- **THEN** no app opens and Fir does not ask

#### Scenario: Userscript
- **WHEN** a userscript sends the page to a `reddit` link and Always Open is saved for it
- **THEN** the app opens without a question

#### Scenario: Subframe with a saved answer
- **WHEN** an embedded ad opens a `reddit` link and Always Open is saved for it
- **THEN** nothing opens

#### Scenario: App Store link
- **WHEN** the user taps a link to the App Store
- **THEN** Fir asks before opening it

#### Scenario: Mail link
- **WHEN** the user taps a `mailto` link and nothing is saved for it
- **THEN** Fir asks before opening Mail

#### Scenario: No app for the link
- **WHEN** the user picks Always Open and no app on the iPhone handles the link
- **THEN** nothing is saved

### Requirement: Autofill fills only the origin it was offered for
Fir SHALL offer and fill saved logins only in https frames, taking the origin from WebKit's frame information, never from the page. The fill SHALL check that the frame is still on that origin in the same JavaScript call that fills, because a frame keeps its identity when it navigates to another site. Autofill SHALL run in its own content world, so a page can neither call nor read it. Filling SHALL require Face ID or the passcode, and private tabs SHALL never save logins. Fir SHALL ask to save a login only after the user's own tap or key in that frame, only for the tab in front or the top link sheet page, and within the page's dialog limit. Text a page's script types SHALL NOT count as the user's. On a change-password form it SHALL offer the new password, as an update of the saved login. Pages in the link sheet SHALL get the same offers as tabs.

#### Scenario: Plain http sign-in page
- **WHEN** the user focuses a sign-in field on an http page
- **THEN** Fir offers no saved login and asks to save nothing

#### Scenario: Frame navigated away
- **WHEN** a frame changes origin between the offer and the fill
- **THEN** nothing is filled

#### Scenario: Password changed
- **WHEN** the user sends a form with the current password and the new one twice
- **THEN** Fir offers to update the saved login to the new password

#### Scenario: Script fills the form
- **WHEN** a page's script types a login into its own form and sends it, with no tap or key from the user
- **THEN** Fir does not ask to save it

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
With HTTPS-Only on (the default), Fir SHALL load http addresses over https and ask before falling back to plain HTTP. A typed address without a scheme SHALL be built as http so the upgrade and its fallback run. Local addresses (localhost, `.local`, single-label names, private IPv4 ranges written as exactly four numbers, local IPv6) SHALL stay on HTTP. A form sent over http SHALL ask first and then send the original request, never resend it over https. A fallback allowed from a private tab or after a certificate failure SHALL last only for the session. Fir SHALL say a site has no secure connection only when the upgraded load itself was sent back to http or failed, never because a page asked for the http address again or replaced that load with another. An upgraded load that the site redirects within itself, such as to its `www.` address, SHALL still count as its own; one redirected to another site SHALL NOT. Sites that keep sending each other back to http SHALL end in an error page without that question. The question SHALL count toward the page's dialog limit.

#### Scenario: Public name that looks like an address
- **WHEN** the user opens `10.1.2.3.example.com` over http
- **THEN** Fir upgrades it to https like any public site

#### Scenario: Site without https
- **WHEN** an upgraded site cannot be reached securely
- **THEN** Fir explains that the connection is not secure and loads over HTTP only if the user continues

#### Scenario: Upgraded page that sends to another http site
- **WHEN** an upgraded page redirects to an http address on a second host, whose https page redirects back to http
- **THEN** Fir asks about the second host once instead of loading the two addresses in a loop

#### Scenario: Page names another site and moves on
- **WHEN** a page asks for another site's http address and then at once for a page of its own that never answers
- **THEN** Fir asks nothing about the other site

#### Scenario: Secure page that lives under www and has no working https
- **WHEN** an upgraded page redirects to its `www.` address, which fails to connect securely or redirects back to the first http address
- **THEN** Fir asks once about the address the user opened

#### Scenario: Two sites that send each other back to http
- **WHEN** each of two sites redirects its https page to the other's http address
- **THEN** Fir stops after a few rounds and says the page never opens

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
The password database key SHALL be readable only on this device while it is unlocked, and keys saved by older builds SHALL move to that class. Fir's files SHALL use the "complete unless open" protection class, so saving still works while page audio plays with the phone locked. When Fir launches while the phone is locked and its saved session or archive cannot be read, it SHALL not save over them and SHALL restore them once data becomes available. Password and history stores SHALL retry an open that failed while locked. A card picture SHALL NOT be written after its tab is closed.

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

### Requirement: Some links always ask
Fir SHALL never offer or honour Always Open for schemes that lead to the App Store, install an app, run a shortcut or open system settings: `itms`, `itmss`, `itms-apps`, `itms-appss`, `itms-services`, `itms-beta`, `marketplace-kit`, `shortcuts`, `workflow`, `app-prefs`, `app-settings` and `prefs`. Never Open SHALL stay available for them.

Rejected: Always Open for the App Store, because ads send people there most.
Rejected: Always Open for Shortcuts, because a link can name a shortcut to run and pass it input, so any site could start the user's shortcuts.

#### Scenario: Choices for an App Store link
- **WHEN** a page opens an App Store link and nothing is saved for it
- **THEN** Fir offers Open Once, Never Open and Cancel, and no Always Open

### Requirement: Private tabs always ask before opening an app
In a private tab Fir SHALL ask with Cancel and Open every time, SHALL ignore saved answers and SHALL save nothing.

#### Scenario: Saved answer and a private tab
- **WHEN** Always Open is saved for `reddit` and a private tab opens a `reddit` link
- **THEN** Fir asks, and the answer is not saved

### Requirement: A page cannot keep sending the user to another app
A tab SHALL open an app without a question only once after a tap on the page or a load the user started in Fir. An answered question uses it up too. Until the next one Fir SHALL ask instead, with the same choices, also after the page reloads or moves itself. The limit on dialogs per page SHALL apply to that question. Windows a page opens SHALL share the opener's one open, and tabs an add-on opens that of the tab in front. A page that arrived from another app SHALL ask first. A page that comes back by itself, at launch or after iOS dropped it, SHALL ask first.

A tab SHALL show one question about another app at a time and refuse further app links until it is answered.

Rejected: counting per page load, because a page that reloads itself starts a new count each time.
Rejected: a question for every link while one is open, because a looping page stacked them and the ones below still asked after Never Open.

#### Scenario: Page that loops
- **WHEN** Always Open is saved for a scheme, a page opens it on a timer, and the user comes back to Fir
- **THEN** Fir asks instead of opening the app again, and Never Open stops it

#### Scenario: One tap, several windows
- **WHEN** Always Open is saved for a scheme and one tap makes a page open three windows with such links
- **THEN** the app opens once and Fir asks about the rest

#### Scenario: Round trip through another app
- **WHEN** Always Open is saved for an app that sends the user back to Fir with a link, and that page opens the app again
- **THEN** Fir asks

#### Scenario: Fir is locked
- **WHEN** Always Open is saved for a scheme and a page opens such a link while Fir's lock is up
- **THEN** no app opens

#### Scenario: Tab restored at launch
- **WHEN** Always Open is saved for a scheme and the tab in front at launch loads such a link by itself
- **THEN** Fir asks instead of leaving for the app

#### Scenario: Next link in the same page
- **WHEN** the user comes back and taps another link of that scheme
- **THEN** the app opens without a question

### Requirement: Tab history on disk
Fir SHALL keep a tab's Back and Forward on disk only in the protected session file, only for regular tabs, and only while Remember History is on. Closing or archiving a tab SHALL remove it. Pages opened while Remember History was off SHALL NOT be written later.

#### Scenario: Private tab
- **WHEN** a private tab has visited several pages and the session is saved
- **THEN** neither the tab nor its pages are in the session file

#### Scenario: Remember History off
- **WHEN** Remember History is off and the session is saved
- **THEN** tabs are saved with their address only

#### Scenario: Pages opened in place while it was off
- **WHEN** the user turns Remember History off, a site changes pages in place, and the user turns it on again
- **THEN** those pages are not in the session file

### Requirement: Clearing history clears tab history on disk
Clearing History SHALL remove the saved Back and Forward of every tab used within the cleared time, and deleting a row there, which deletes every address of that site with that title, of every tab whose list holds one of them. Recently Closed SHALL lose what was cleared, and SHALL be emptied on sign-out. Turning Remember History off and signing out SHALL do so for all tabs. An open tab's earlier pages SHALL NOT be written again.

#### Scenario: Clearing history
- **WHEN** the user clears All History and Fir is relaunched
- **THEN** every tab opens on its page with no Back or Forward

#### Scenario: Deleting one page
- **WHEN** the user deletes a page in History that is under Back in an open tab, and Fir is relaunched
- **THEN** the tab opens on its page with no Back or Forward

#### Scenario: Sign-out
- **WHEN** the user signs out of the Mozilla account and Fir is relaunched
- **THEN** History is empty and no tab has a Back from before the sign-out

### Requirement: Sent forms stay off the disk
A tab whose Back or Forward list holds a sent form SHALL be saved with its address only, because WebKit keeps the form's fields, passwords included, with the entry.

#### Scenario: Password form without a redirect
- **WHEN** the user signs in on a site that answers the form itself, and the session is saved
- **THEN** the password is not in the session file, and after a relaunch the tab opens on its address with no Back

#### Scenario: Sign-in answered with a redirect
- **WHEN** the user signs in on a site that redirects after the form, and the session is saved
- **THEN** the tab's Back and Forward are saved, and the password is not in the file

### Requirement: Web links open their app as the user answered
A tapped `http` or `https` link to another site, in a tab or the link sheet, and what it redirects to within 5 seconds, SHALL open that site's app only through Fir's own rules; WebKit SHALL open none by itself. The first link to a site SHALL open its app at once, if iOS says one takes it, and Fir SHALL note the site. After that Fir SHALL ask, naming the site, and offer Open Once, Always Open, Never Open and Open in Fir.

Always Open and Never Open SHALL be saved for that site only, apart from the answers for schemes. The sites of the App Store, TestFlight and iCloud SHALL offer no Always Open, as their schemes don't. One tap SHALL open at most one app without a question. A link no app takes SHALL load in Fir without a question on a site not noted. Links within a site, links from a subframe, forms, scripts with no tap, and addresses opened from Fir's own screens SHALL load in Fir.

Rejected: leaving such links to iOS, because saved answers then covered only half of the links to an app (GitHub issue 7, 2026-12-29).
Rejected: asking on the first link too, because iOS does not tell ahead whether an app takes it, so every site would ask.
Rejected: one switch for all web links, because the owner wants the same question as for schemes.

#### Scenario: First link to a site with an app
- **WHEN** the user taps a link to Maps on a page for the first time
- **THEN** Maps opens without a question

#### Scenario: Second link
- **WHEN** the user comes back and taps a link to Maps again
- **THEN** Fir asks, naming `maps.apple.com`, with Open Once, Always Open, Never Open and Open in Fir

#### Scenario: Never Open
- **WHEN** the user has chosen Never Open for a site and taps a link to it
- **THEN** the page loads in Fir without a question

#### Scenario: Site without an app
- **WHEN** the user taps a link to a site no app here takes
- **THEN** the page loads in Fir without a question

#### Scenario: Script long after the tap
- **WHEN** a tapped link leads to a download, and a minute later a script sends the page to a site with an app
- **THEN** the site loads in Fir

#### Scenario: Pinned tab
- **WHEN** the user taps a link to another site in a pinned tab, thinks for a while and picks Open in Fir
- **THEN** it opens in a tab beside, and the pinned tab keeps its page

#### Scenario: Short link
- **WHEN** the user taps a link that redirects to a site with Always Open
- **THEN** the app opens

#### Scenario: App deleted
- **WHEN** the user picks Open Once for a site whose app is no longer on the iPhone
- **THEN** the page loads in Fir, and the next link to the site does not ask

### Requirement: Web links in private tabs open no app unasked
In a private tab a web link SHALL open an app only after a question, which offers Open Once and Open in Fir. A link to a site not noted SHALL load in Fir. Private tabs SHALL note no site, save no answer and follow none.

#### Scenario: Site not noted
- **WHEN** the user taps a link to a site with an app in a private tab, and Fir has not noted that site
- **THEN** the page loads in the private tab

#### Scenario: Always Open saved
- **WHEN** Always Open is saved for a site and the user taps a link to it in a private tab
- **THEN** Fir asks first

### Requirement: Noted sites go with history
The note that a site has an app here SHALL be dropped when History is cleared, when a page of that site is deleted from History, on sign-out, with website data, and for a site the user forgets. While Remember History is off it SHALL not reach the disk, nor later when it is turned on. Saved answers SHALL stay until the user deletes them.

#### Scenario: Clearing history
- **WHEN** the user clears History after an app opened from a link and gave no answer to keep
- **THEN** nothing on the iPhone tells that Fir opened a link to that site

### Requirement: Voice search listens only on request
Fir SHALL use the microphone for itself only after the user asks for a voice search, and SHALL let go of it when listening ends, the sheet closes, Fir locks or Fir goes to the background. Under Lock Fir, listening SHALL NOT start until the user has unlocked. A request still waiting when the user leaves Fir SHALL be dropped. Fir SHALL NOT listen while something covers the search field. Speech SHALL be recognized on the device; audio MUST NOT be stored or sent anywhere.

#### Scenario: Voice button with Fir locked
- **WHEN** Lock Fir is on and the user taps Voice Search on the widget
- **THEN** the lock screen shows first, and Fir listens only after it is unlocked

#### Scenario: Leaving while listening
- **WHEN** the user leaves Fir while it is listening
- **THEN** the microphone is released

#### Scenario: Request left waiting
- **WHEN** What's New holds a voice request back, and the user leaves Fir and returns later
- **THEN** closing What's New does not start listening

#### Scenario: Link sheet open
- **WHEN** the user asks for a voice search with a link sheet open
- **THEN** the link sheet closes, and the listening field is in front

### Requirement: Sign-out is finished
A sign-out SHALL be finished even if Fir is closed: the wipe owed SHALL be kept on disk and done at the next launch before any sync, and no sign-in SHALL start before it ends. A store that cannot be wiped SHALL lose its files at the next launch, so a damaged one never blocks signing in, and Settings > Sync SHALL say that Fir needs to be opened again. A new install SHALL start signed out, though the keychain keeps the account of a deleted app. An update SHALL never sign out.

#### Scenario: Fir closed during a sign-out
- **WHEN** the user signs out while a sync runs and closes Fir at once
- **THEN** the next launch removes passwords, history and bookmarks before anything syncs

### Requirement: A sign-in Mozilla ended can be renewed
When Mozilla ends this iPhone's sign-in, Fir SHALL stop syncing, keep local data and offer Sign In Again in Settings > Sync. Nothing SHALL sync until the account is confirmed to be the same one, by Mozilla's account ID and not by the email, which the user can change. For another account the local data SHALL be removed first. Settings > Sync SHALL say so before the sign-in, also when only the data is left and the sign-in itself is gone.

#### Scenario: Device removed from the account
- **WHEN** the user removes this iPhone in their Mozilla account and opens Settings > Sync
- **THEN** Sign In Again is offered and nothing on the iPhone is removed

#### Scenario: Same account with a new email
- **WHEN** the user changes the email of their Mozilla account and signs in again
- **THEN** nothing on the iPhone is removed

#### Scenario: Another account
- **WHEN** the user signs in again with a different account
- **THEN** the first account's data is removed and none of it reaches the second
