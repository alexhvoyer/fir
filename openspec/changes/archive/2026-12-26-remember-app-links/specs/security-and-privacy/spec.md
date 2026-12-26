# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Other apps open only from the page, after asking`
- TO: `### Requirement: Other apps open only from the page, as the user answered`

## MODIFIED Requirements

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

## ADDED Requirements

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

### Requirement: Web links with their own app are left to iOS
A tapped `http` or `https` link whose site belongs to an installed app SHALL be left to iOS, which opens that app at once. Fir SHALL not ask about it and SHALL save no answer for it.

Rejected: keeping such links in Fir, because it changes what iOS does everywhere else and needs an undocumented WebKit value (owner, 2026-12-26).
Rejected: asking first, because iOS does not tell ahead whether an app takes a web link, so every link would ask.

#### Scenario: Site with an app
- **WHEN** the user taps an `https` link to Maps on a page
- **THEN** Maps opens without a question from Fir
