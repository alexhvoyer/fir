# Spec Delta

## ADDED Requirements

### Requirement: Choosing a default workspace
Settings > Workspaces SHALL offer a Default Workspace choice: None, or one of the Zen workspaces. The default SHALL be in effect only while Zen lists that workspace; otherwise Fir SHALL behave as with None and keep the choice. Zen SHALL never be told of the default.

#### Scenario: Pick a default
- **WHEN** the user picks a workspace as Default Workspace
- **THEN** it stands first in the workspace switcher, right after Private

#### Scenario: Default deleted in Zen
- **WHEN** the default workspace is deleted in Zen, or Zen Workspaces sync is turned off
- **THEN** Fir shows this iPhone's own tabs again and links open as with None
- **AND** if Zen lists the workspace again, it is the default again

### Requirement: The default workspace replaces this iPhone's tabs
While a default workspace is in effect, Fir SHALL show no section of this iPhone's own tabs. Every tab that would go among them SHALL go into the default workspace, and tabs already there SHALL move into it as ordinary cards. Tabs in local folders SHALL become loose cards. Local pins SHALL stay stored but not shown. Private tabs SHALL never move.

#### Scenario: Confirm the move
- **WHEN** the user picks a default while this iPhone has 5 open tabs of its own
- **THEN** Fir asks to move the 5 tabs into that workspace, and nothing changes if the user cancels

#### Scenario: Tabs moved in
- **WHEN** the user confirms
- **THEN** the 5 tabs appear as cards in the default workspace, in their order, and the "5 Tabs" item leaves the switcher

#### Scenario: Clear the default
- **WHEN** the user sets Default Workspace back to None
- **THEN** the moved tabs stay in the workspace, this iPhone's tabs section returns, and local pins show there again

### Requirement: Arrivals open in the default workspace
While a default workspace is in effect, links from other apps, Open in Fir from the share extension, searches from Spotlight and Shortcuts, and tabs sent from Zen SHALL open in the default workspace, whatever tab is in front.

#### Scenario: Another workspace in front
- **WHEN** a tab of another Zen workspace is in front and a link arrives from another app
- **THEN** the link opens in a new tab of the default workspace, in front

#### Scenario: Tabs sent from Zen
- **WHEN** three tabs are sent from Zen while a default is in effect
- **THEN** all three open in the default workspace, the last one in front
