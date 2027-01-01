# Spec Delta

## ADDED Requirements

### Requirement: Home Screen widget with three buttons
The small and medium Home Screen widgets SHALL offer three buttons: Search, New Private Tab and Voice Search. Search SHALL open the search sheet for a new tab, New Private Tab the search sheet for a private tab, and Voice Search the search sheet already listening. A tap outside the buttons SHALL open search. The Lock Screen circle SHALL stay a single Search button. Widgets placed before this change SHALL keep working and get the new look.

#### Scenario: Private tab from the widget
- **WHEN** the user taps New Private Tab on the widget
- **THEN** Fir opens the search sheet for a private tab, with the keyboard, from a closed Fir as from one in the background

#### Scenario: Voice from the widget
- **WHEN** the user taps Voice Search on the widget and has allowed the microphone
- **THEN** Fir opens the search sheet and is listening

#### Scenario: Tap beside the buttons
- **WHEN** the user taps the widget outside its buttons
- **THEN** Fir opens the search sheet for a new tab

### Requirement: Search from outside a page goes in front of the link sheet
A search asked for from the widget, a control, a quick action or the keyboard SHALL close an open link sheet, as pulling it down does: the search would open under it.

#### Scenario: Search with a link sheet open
- **WHEN** a link sheet is open and the user taps Search on the widget
- **THEN** the link sheet closes and the search sheet is in front
