# Spec Delta

## ADDED Requirements

### Requirement: Search by voice
While listening, the search sheet SHALL show that it listens and offer a way to stop, and the words SHALL appear in the field as they are recognized. After a pause in speech the field's text SHALL open as if Go was pressed. Typing, stopping or closing the sheet SHALL end listening and open nothing.

#### Scenario: Spoken search
- **WHEN** the user speaks a query and then pauses
- **THEN** the words are in the field and the search opens

#### Scenario: Nothing said
- **WHEN** the sheet listens and the user says nothing
- **THEN** listening ends, the keyboard stays up and nothing opens

#### Scenario: Called off
- **WHEN** the user types or taps stop while speaking
- **THEN** listening ends, the words so far stay in the field and nothing opens

### Requirement: Voice search language and refused microphone
The language SHALL be the keyboard's, also when the keyboard is switched before the first word. When the language cannot be recognized on the device, the field SHALL say why it is not listening and stay usable with the keyboard. When the microphone is refused, Fir SHALL say how to allow it and offer to type instead.

#### Scenario: Keyboard in another language
- **WHEN** the user has a Russian keyboard up as listening starts
- **THEN** Russian speech is recognized

#### Scenario: Microphone refused
- **WHEN** the user has refused Fir the microphone
- **THEN** Fir says how to allow it, with a button to Settings and one that opens the search sheet for typing
