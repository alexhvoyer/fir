# Spec Delta

## ADDED Requirements

### Requirement: Bottom bar gives way to the find bar
While the system's find bar is up, Fir's bar at the bottom of the screen SHALL fade out and take no touches, and SHALL come back when find ends for any reason. A bar at the top of the screen, and the Duo's button column, SHALL stay, because the find bar does not cover them.

Rejected: a morph between the two bars, because iOS draws the find bar in the keyboard's window, out of Fir's reach.

#### Scenario: Keyboard put away during find
- **WHEN** the user presses the search key and the find bar drops to the bottom of the screen
- **THEN** only the find bar is there, with nothing of Fir's bar under it

#### Scenario: Find closed
- **WHEN** the user closes find, or the page opens a new tab
- **THEN** Fir's bar is back
