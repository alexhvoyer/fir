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

### Requirement: Settings search finds every page
Settings search SHALL find every page by its own name, as well as What's New and Show Onboarding.

#### Scenario: Searching a page name
- **WHEN** the user searches Settings for "downloads"
- **THEN** the Downloads page is listed

### Requirement: History search covers all visits
Searching History SHALL look through every stored visit, and Clear SHALL stay available during a search.

#### Scenario: An old page
- **WHEN** the user searches for a page visited hundreds of pages ago
- **THEN** it is listed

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

### Requirement: Saved answers for other apps are listed in Settings
Settings > Privacy & Security SHALL have a page, Opening Other Apps, that lists each website and each scheme with a saved answer, in two sections. The user SHALL be able to switch an entry between Always Open and Never Open and delete it, after which Fir asks again. A scheme or website that may not be opened without asking SHALL offer no Always Open there. With nothing saved the page SHALL say when Fir asks and that answers show up here. Settings search SHALL find the page. A change SHALL apply to the next link, without a reload.

Rejected: adding a scheme by hand, because the question already saves one and few people know an app's scheme.

#### Scenario: Change an answer
- **WHEN** the user switches `reddit` from Always Open to Never Open and returns to an open page
- **THEN** the next `reddit` link on it opens nothing

#### Scenario: Delete an answer
- **WHEN** the user swipes an entry away
- **THEN** Fir asks at the next link of that scheme or to that website

#### Scenario: Website and scheme of one app
- **WHEN** Always Open is saved for `reddit.com` and Never Open for `reddit`
- **THEN** the page lists both, each with its own answer

#### Scenario: Nothing saved
- **WHEN** the user opens the page before saving any answer
- **THEN** it explains where answers come from
