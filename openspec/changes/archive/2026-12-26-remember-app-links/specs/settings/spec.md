# Spec Delta

## ADDED Requirements

### Requirement: Saved answers for other apps are listed in Settings
Settings > Privacy & Security SHALL have a page, Opening Other Apps, that lists each scheme with a saved answer. The user SHALL be able to switch an entry between Always Open and Never Open and delete it, after which Fir asks again. A scheme that may not be opened without asking SHALL offer no Always Open there. With nothing saved the page SHALL say that Fir asks each time and that answers show up here. Settings search SHALL find the page. A change SHALL apply to the next link, without a reload.

Rejected: adding a scheme by hand, because the question already saves one and few people know an app's scheme.

#### Scenario: Change an answer
- **WHEN** the user switches `reddit` from Always Open to Never Open and returns to an open page
- **THEN** the next `reddit` link on it opens nothing

#### Scenario: Delete an answer
- **WHEN** the user swipes an entry away
- **THEN** Fir asks at the next link of that scheme

#### Scenario: Nothing saved
- **WHEN** the user opens the page before saving any answer
- **THEN** it explains where answers come from
