# Spec Delta

## ADDED Requirements

### Requirement: Back and Forward survive a relaunch
A regular tab SHALL keep its Back and Forward list when Fir is relaunched, also through several relaunches without being opened. When the saved list cannot be read, or its current page is not the tab's address, Fir SHALL load the tab's address. The restored page SHALL be loaded afresh, not left as WebKit's cached copy.

#### Scenario: Back the next day
- **WHEN** the user makes three searches in one tab, iOS ends Fir overnight, and the user opens Fir and taps Back
- **THEN** the tab goes back to the second search, and then to the first

#### Scenario: Tab not opened for a while
- **WHEN** Fir is relaunched twice and a background tab is opened only after the second launch
- **THEN** its Back still leads to the pages it had

#### Scenario: Launch without a network
- **WHEN** a restored tab cannot load its page and the user taps Try Again once the network is back
- **THEN** the page loads with the Back and Forward it had

#### Scenario: News page the next day
- **WHEN** a tab was left on a news site's front page and is opened after a relaunch the next day
- **THEN** it shows today's page, not yesterday's copy
