# Spec Delta

## ADDED Requirements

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
