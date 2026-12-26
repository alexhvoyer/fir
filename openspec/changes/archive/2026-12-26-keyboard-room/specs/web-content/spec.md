# Spec Delta

## ADDED Requirements

### Requirement: A page makes room for the keyboard
While a field in the page or find on page holds the keyboard, Fir SHALL let the page scroll until its end is above what the keyboard covers, and SHALL take that room back when the keyboard leaves. The room SHALL go only into the scroll view's inset. A keyboard raised by Fir's own search or sheets, and an iPad keyboard floating over the page, SHALL leave the page as it is.

Rejected: adding the keyboard to the obscured insets, because it lifts fixed footers.

#### Scenario: Field at the end of a page as tall as the screen
- **WHEN** the user taps the question field at the bottom of a chat page
- **THEN** the field comes up above the keyboard, and the page returns to its place when the keyboard closes

#### Scenario: Match at the end of a page
- **WHEN** find on page finds text in the last lines of a page
- **THEN** the match is visible above the find bar and the keyboard

#### Scenario: Fir's own search
- **WHEN** the user opens Fir's search over a page
- **THEN** the page does not scroll
