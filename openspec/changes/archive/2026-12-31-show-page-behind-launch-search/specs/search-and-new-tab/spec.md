# Spec Delta

## ADDED Requirements

### Requirement: Search opened by the launch
With Open Search at Launch on, Fir SHALL show the page as soon as it is drawn and open search over it, never over black. The panel SHALL rise with the keyboard, or after 0.8 seconds when none shows. No picture of the screen SHALL be taken while Fir is locked.

Rejected: opening search after the first frame (the keyboard came later too); building the deck after the launch (0.05 s, and a page lifted at once had none).

#### Scenario: Cold launch on a page
- **WHEN** Open Search at Launch is on, the last tab shows a page and Fir is launched cold
- **THEN** the page appears first, then search and the keyboard rise together over it and the page steps back, dimmed

#### Scenario: Page changed behind search
- **WHEN** the page reloads differently from its saved picture while search is open, and search is closed
- **THEN** the picture fades into the page, with no jump in one frame

#### Scenario: Hardware keyboard
- **WHEN** the same launch happens with a hardware keyboard and no on-screen one
- **THEN** the panel rises within a second

#### Scenario: Locked launch
- **WHEN** Lock Fir is also on and the user unlocks after the launch
- **THEN** the page is behind search, not a picture of the lock
