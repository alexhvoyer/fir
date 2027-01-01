# Spec Delta

## ADDED Requirements

### Requirement: Voice search listens only on request
Fir SHALL use the microphone for itself only after the user asks for a voice search, and SHALL let go of it when listening ends, the sheet closes, Fir locks or Fir goes to the background. Under Lock Fir, listening SHALL NOT start until the user has unlocked. A request still waiting when the user leaves Fir SHALL be dropped. Fir SHALL NOT listen while something covers the search field. Speech SHALL be recognized on the device; audio MUST NOT be stored or sent anywhere.

#### Scenario: Voice button with Fir locked
- **WHEN** Lock Fir is on and the user taps Voice Search on the widget
- **THEN** the lock screen shows first, and Fir listens only after it is unlocked

#### Scenario: Leaving while listening
- **WHEN** the user leaves Fir while it is listening
- **THEN** the microphone is released

#### Scenario: Request left waiting
- **WHEN** What's New holds a voice request back, and the user leaves Fir and returns later
- **THEN** closing What's New does not start listening

#### Scenario: Link sheet open
- **WHEN** the user asks for a voice search with a link sheet open
- **THEN** the link sheet closes, and the listening field is in front
