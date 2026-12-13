# Spec Delta

## MODIFIED Requirements

### Requirement: Address edited in the bar in Start Page style
In Start Page style, wherever the address bar sits at the bottom of the screen, tapping the address SHALL put the search field in the bar's place with no sheet, the keyboard rising at once, and Cancel where the tabs button was. Where the bar sits at the top (iPhone on its side, iPad) Fir SHALL use the search sheet, and turning the phone with the field in the bar SHALL move the search into the sheet, never both at once. Search Sheet style SHALL keep the sheet for editing too. New-tab requests from outside the bar (Command-T, the New Private Tab quick action, the Search and New Private Tab controls) SHALL open the search sheet; the New Tab control and quick action follow the New Tab style instead.

Rejected: making Search Sheet style edit in the bar as well, because the owner wants both styles kept distinct.
Rejected: drawing the field inside the page view, because that view ignores the keyboard and the field sat under it.

#### Scenario: Tap the address
- **WHEN** Start Page style is on, the phone is upright and the user taps the address
- **THEN** the field takes the bar's place, rides up on the keyboard, and no sheet appears

#### Scenario: Turn the phone
- **WHEN** the field is in the bar and the user turns the phone on its side
- **THEN** the search moves into the sheet
