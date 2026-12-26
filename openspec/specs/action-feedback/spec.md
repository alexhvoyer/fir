# action-feedback Specification

## Purpose

How Fir confirms a quick action, such as Copy Link, Pin or adding a bookmark: one glass capsule with a haptic and a VoiceOver announcement, the same everywhere, so the user knows the action took effect without each place drawing its own checkmark.

## Requirements

### Requirement: Quick actions confirm the same way everywhere
Copy Link, Pin Tab and Unpin Tab, Add Bookmark and Remove Bookmark, Add to Essentials and Remove from Essentials, and Save Image SHALL confirm with a short capsule under the Dynamic Island (or under the status bar on devices without one) and a haptic, wherever the action is offered: the page menu, the link sheet, tab and tile context menus, the start page and the bookmarks list. VoiceOver SHALL announce the same text. A failed action SHALL show no success capsule; it SHALL give the error haptic and keep any error message it shows today.

Rejected: a per-place confirmation, such as a checkmark replacing the button icon, because the same action then confirmed differently in each place.

#### Scenario: Copy a link from a tile
- **WHEN** the user picks Copy Link in a pinned tile's context menu
- **THEN** a capsule reading "Link Copied" slides down under the Dynamic Island with a success haptic and leaves by itself about 1.5 seconds later

#### Scenario: Pin from the card menu
- **WHEN** the user picks Pin in a tab card's context menu
- **THEN** a capsule reading "Pinned" shows with a haptic

### Requirement: Confirmation capsule shows over everything but the lock
The capsule SHALL show above sheets, menus and the keyboard, SHALL take no touches, and SHALL never show while the app lock covers the screen. Its text SHALL name the action only, never a page's title, address or content. A new confirmation SHALL replace the one on screen. With Reduce Motion the capsule SHALL fade in and out without sliding.

#### Scenario: Copy from the page menu
- **WHEN** the user picks Copy Link in the page menu sheet
- **THEN** the capsule shows above the sheet and the sheet stays usable under it

#### Scenario: Locked
- **WHEN** a private tab's lock covers the screen as a confirmation would show
- **THEN** no capsule is visible over the lock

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
