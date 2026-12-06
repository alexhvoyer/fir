# settings Specification

## Purpose
Settings is a sheet that zooms out of its button and holds Fir's preferences in a navigation stack of pages. These requirements make the back swipe on a settings page go back one page instead of closing all of Settings.

## Requirements

### Requirement: Settings opens as a zoom sheet
Fir SHALL present Settings as a system sheet with the zoom transition from the settings button, and as a plain sheet when Reduce Motion is on.

Rejected: a full page sliding in from the right, because it loses the zoom from the button and needs a custom transition.

#### Scenario: Open and close Settings
- **WHEN** the user taps the settings button and then Close
- **THEN** Settings grows out of the button and shrinks back into it

### Requirement: Edge swipe on a subpage goes back
Settings SHALL push page values onto a navigation path and disable the sheet's interactive dismiss whenever that path is not empty, so the edge swipe on a subpage goes back one page instead of closing Settings. On the main page, swipe down and Close SHALL close it.

Rejected: plain `NavigationLink(destination:)` links, because path depth is what drives the dismiss lock and without it the zoom sheet's own edge swipe closed all of Settings.

#### Scenario: Back swipe in a subpage
- **WHEN** the user is in a settings subpage, also two levels deep (Search, then an engine), and swipes from the left edge
- **THEN** it goes back one page, can be called off, and never closes Settings

#### Scenario: Close from the main page
- **WHEN** the user is on the main settings page and swipes down or taps Close
- **THEN** Settings closes

#### Scenario: Opened on Workspaces
- **WHEN** Settings is opened on Workspaces from the tab overview
- **THEN** that page starts pushed, so swipe down does not close Settings until the user goes Back
