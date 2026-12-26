# Spec Delta

## ADDED Requirements

### Requirement: A refused app link says so
When Never Open refuses a link the user tapped, Fir SHALL show the capsule "App Link Blocked" with the error haptic and the same words for VoiceOver. The capsule SHALL name neither the scheme nor the site, because a page chooses both. A link opened by a script without a tap SHALL be refused with no capsule and no haptic.

Rejected: refusing silently in every case, because a tapped link that does nothing looks broken.
Rejected: a capsule for scripts too, because a page could keep it on screen.

#### Scenario: Tapped link
- **WHEN** Never Open is saved for `reddit` and the user taps a `reddit` link
- **THEN** the capsule shows "App Link Blocked" and the page stays as it was

#### Scenario: Scripted link
- **WHEN** Never Open is saved for `reddit` and a page's script opens a `reddit` link on a timer
- **THEN** nothing shows
