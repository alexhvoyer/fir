# system-integration Specification

## Purpose
Fir works with the rest of iOS: it can be the default browser, so links from other apps open in it; it takes searches handed over by Spotlight and Shortcuts; and it appears in the system share sheet to open a link in Fir or send it to another device. Each entry point keeps private tabs private and treats text from outside the app as untrusted.

## Requirements

### Requirement: Fir as the default browser
Fir SHALL be eligible as the iOS default browser and SHALL open http and https links handed over by other apps. An arriving link SHALL open in a new tab in front, closing any open sheet. If a private tab is in front, the link SHALL open among this device's regular tabs, never in the private space. While a default workspace is in effect, an arriving link SHALL open in that workspace, whatever tab is in front.

#### Scenario: Link from another app
- **WHEN** Fir is the default browser and the user taps a web link in another app while a Fir sheet is open
- **THEN** Fir comes forward, the sheet closes, and the link opens in a new tab in front

#### Scenario: Private tab in front
- **WHEN** a link arrives from another app while a private tab is in front
- **THEN** it opens in a new regular tab, not a private one

#### Scenario: Private tab in front with a default workspace
- **WHEN** a link arrives from another app while a private tab is in front and a default workspace is in effect
- **THEN** it opens in a new tab of the default workspace, not a private one

### Requirement: Default browser status in Settings
Settings > General SHALL show whether Fir is the default browser ("Fir" or "Not Fir"), with a button that opens iOS Settings and, unless Fir is the default, a footer saying where to choose it. When iOS gives no answer, the row SHALL show nothing rather than "Not Fir", and Fir SHALL wait for the retry date iOS gives before asking again. A web link arriving from another app SHALL mark Fir as the default.

#### Scenario: Status unknown
- **WHEN** iOS declines to say whether Fir is the default browser
- **THEN** the row shows the last known answer, or nothing if none is known

### Requirement: Searches from Spotlight and Shortcuts
Fir SHALL accept a query from Spotlight's search-in-app continuation and from its search intent (iOS 27 and later), and SHALL open it as a search with the user's chosen engine in a new tab. Text from these sources MUST always be searched and never opened as an address, because it comes from outside the app. The search SHALL open as a tab, not in the link sheet.

Spotlight's own Websites and Suggestions sections belong to the system and carry the default browser's badge; Fir gets no Spotlight row for an arbitrary query, which would likely need indexed items.

Rejected: a second, iOS 26 search intent beside the iOS 27 one, because it duplicated it and neither reached Spotlight.

#### Scenario: Query that looks like an address
- **WHEN** Spotlight or Shortcuts hands Fir the text "example.com"
- **THEN** Fir searches for "example.com" with the chosen engine and does not load the site directly

### Requirement: Share extension
Fir SHALL appear in the system share sheet for web links and for text containing one. Its sheet SHALL show the page title and host, an Open in Fir action, and a Send to Device list of the account's devices that accept tabs. Shared text SHALL be searched for its first web link. With no web link, the sheet SHALL say it opens and sends web links only. Signed out of Fir, Send to Device SHALL ask the user to sign in to their Mozilla account in Fir.

#### Scenario: Open in Fir from Safari
- **WHEN** the user shares a page from Safari and taps Open in Fir
- **THEN** Fir opens the link in a new tab in front

#### Scenario: Link shared as text
- **WHEN** a messenger shares a message whose text contains a link
- **THEN** the sheet finds the link, and Open in Fir opens it

#### Scenario: Send to Device
- **WHEN** a signed-in user picks a device under Send to Device
- **THEN** the tab is sent, a tick shows beside the device, and the sheet closes a moment later

### Requirement: Share extension uses the app's sign-in
The share extension SHALL read the app's own Mozilla sign-in from the app's keychain group, so nothing moves and nobody is signed out. It MUST NOT fetch or handle received tabs; those are delivered to the app only. The share extension and the app SHALL share one copy of Mozilla's components.

Rejected: linking Mozilla's components into the app and the extension separately, because each target carried its own copy and the download grew markedly. The app lock does not cover the share extension; this is accepted.

#### Scenario: Signed in in the app
- **WHEN** the user is signed in to Fir and opens Fir's share sheet in another app
- **THEN** the account's devices are listed without signing in again

### Requirement: Open in Fir accepts web links only
Fir's own URL scheme, used by its widget and share extension, SHALL open only http and https addresses with a host. Pages MUST NOT be able to navigate to Fir's scheme: such a navigation SHALL be cancelled, so a private tab cannot bounce a link into a regular one.

#### Scenario: Page links to Fir's scheme
- **WHEN** a page links to Fir's open URL with another address inside
- **THEN** nothing happens: no dialog and no new tab

#### Scenario: Non-web address
- **WHEN** another app calls Fir's open URL with a file or script address inside
- **THEN** Fir opens nothing

### Requirement: Private tabs give Fir's extension no link
When the user shares from a private tab, Fir's own share extension SHALL receive no link, so the address cannot reach a regular tab or another device. Other share targets SHALL still receive the URL. This holds for a private link sheet too.

#### Scenario: Sharing a private tab
- **WHEN** the user opens the share sheet on a private tab and picks Fir
- **THEN** Fir's sheet shows No Link

### Requirement: Controls for Control Center, the Lock Screen and the Action Button
Fir SHALL offer three controls. Search, with a magnifying glass, SHALL open the search sheet for a new tab in either New Tab style. New Tab, with the system new-tab symbol, SHALL open a new tab as the New Tab setting has it. New Private Tab SHALL open the search sheet for a private tab. Each SHALL close any open sheet first. A New Tab control placed before this change SHALL keep working.

The Home Screen quick action New Tab SHALL behave like the New Tab control and use the same symbol.

Rejected: a bare plus for New Tab, because on the Lock Screen it did not read as Fir's or as a tab.

#### Scenario: Search control in Start Page style
- **WHEN** the New Tab style is Start Page and the user taps the Search control on the Lock Screen
- **THEN** Fir opens with the search sheet up and the keyboard ready

#### Scenario: New Tab control in Start Page style
- **WHEN** the New Tab style is Start Page and the user taps the New Tab control
- **THEN** Fir opens a new tab showing the full start page, with no search sheet

#### Scenario: New Tab control in Search Sheet style
- **WHEN** the New Tab style is Search Sheet and the user taps the New Tab control
- **THEN** Fir opens the search sheet for a new tab

#### Scenario: Control tapped while a private tab is in front
- **WHEN** a private tab is in front and the user taps the Search or New Tab control
- **THEN** the new tab is a regular tab, not a private one

#### Scenario: New Tab quick action in Start Page style
- **WHEN** the New Tab style is Start Page and the user picks New Tab from the Home Screen icon's menu
- **THEN** Fir opens a new tab showing the full start page, as the New Tab control does

### Requirement: Home Screen widget with three buttons
The small and medium Home Screen widgets SHALL offer three buttons: Search, New Private Tab and Voice Search. Search SHALL open the search sheet for a new tab, New Private Tab the search sheet for a private tab, and Voice Search the search sheet already listening. A tap outside the buttons SHALL open search. The Lock Screen circle SHALL stay a single Search button. Widgets placed before this change SHALL keep working and get the new look.

#### Scenario: Private tab from the widget
- **WHEN** the user taps New Private Tab on the widget
- **THEN** Fir opens the search sheet for a private tab, with the keyboard, from a closed Fir as from one in the background

#### Scenario: Voice from the widget
- **WHEN** the user taps Voice Search on the widget and has allowed the microphone
- **THEN** Fir opens the search sheet and is listening

#### Scenario: Tap beside the buttons
- **WHEN** the user taps the widget outside its buttons
- **THEN** Fir opens the search sheet for a new tab

### Requirement: Search from outside a page goes in front of the link sheet
A search asked for from the widget, a control, a quick action or the keyboard SHALL close an open link sheet, as pulling it down does: the search would open under it.

#### Scenario: Search with a link sheet open
- **WHEN** a link sheet is open and the user taps Search on the widget
- **THEN** the link sheet closes and the search sheet is in front

### Requirement: Keyboard shortcuts act on what is in front
Shortcuts for the page (Reload, Find, Back, Forward, Close Tab, next and previous tab) SHALL do nothing while a sheet, an alert or a search is over it.

#### Scenario: Close Tab over Settings
- **WHEN** the user presses Command-W with Settings open
- **THEN** no tab closes
