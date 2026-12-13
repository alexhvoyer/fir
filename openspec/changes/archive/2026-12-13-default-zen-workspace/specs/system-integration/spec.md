# Spec Delta

## MODIFIED Requirements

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
