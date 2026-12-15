# Spec Delta

## MODIFIED Requirements

### Requirement: Fir as the default browser
Fir SHALL be eligible as the iOS default browser and SHALL open http and https links handed over by other apps. An arriving link SHALL open in a new tab in front, closing any open sheet. If a private tab is in front, the link SHALL open among this device's regular tabs, never in the private space. While a default workspace is in effect, an arriving link SHALL open in that workspace, whatever tab is in front. With Open Links in a Sheet on, these rules SHALL apply once the link becomes a tab.

#### Scenario: Link from another app
- **WHEN** Fir is the default browser, Open Links in a Sheet is off, and the user taps a web link in another app while a Fir sheet is open
- **THEN** Fir comes forward, the sheet closes, and the link opens in a new tab in front

#### Scenario: Private tab in front
- **WHEN** a link arrives from another app while a private tab is in front
- **THEN** it opens in a new regular tab, not a private one

#### Scenario: Private tab in front with a default workspace
- **WHEN** a link arrives from another app while a private tab is in front and a default workspace is in effect
- **THEN** it opens in a new tab of the default workspace, not a private one

## ADDED Requirements

### Requirement: Links from other apps open in the link sheet
While Open Links in a Sheet is on, a web link from another app SHALL open in the link sheet over the tab in front, closing any other sheet and any glances. Its target SHALL default to the default workspace, else the front tab's workspace, never the private space. A link arriving while the sheet is up SHALL replace its page and keep a target the user picked. The share extension's Open in Fir SHALL still open a tab.

#### Scenario: Link in the sheet
- **WHEN** Open Links in a Sheet is on and the user taps a web link in another app
- **THEN** Fir comes forward with the link in the link sheet over the tab that was in front, and the deck has the same tabs as before

#### Scenario: Second link
- **WHEN** another link arrives while the link sheet is up
- **THEN** the sheet shows the new link, and the first is not kept as a tab

#### Scenario: Private tab in front
- **WHEN** a link arrives into the sheet while a private tab is in front and no default workspace is in effect
- **THEN** the target is a regular workspace, and the page loads with regular website data

#### Scenario: Open in Fir from the share sheet
- **WHEN** the user taps Open in Fir in the share extension
- **THEN** the link opens in a new tab in front, not in the sheet

### Requirement: Open Links in a Sheet switch
Settings > Tabs SHALL have an Open Links in a Sheet switch, on by default. Off SHALL open links from other apps directly as a tab in front. Glances SHALL not depend on it.

#### Scenario: Switch off
- **WHEN** the user turns Open Links in a Sheet off and taps a link in another app
- **THEN** the link opens in a new tab in front with no sheet
