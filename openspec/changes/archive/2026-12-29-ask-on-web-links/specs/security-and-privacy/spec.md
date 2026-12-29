# Spec Delta

## REMOVED Requirements

### Requirement: Web links with their own app are left to iOS

**Reason**: The user who asked for saved answers expects them for web links too, and iOS does tell whether an app takes a link when asked to open it.
**Migration**: "Web links open their app as the user answered" replaces it.

## ADDED Requirements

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
