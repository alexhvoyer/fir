# Spec Delta

## ADDED Requirements

### Requirement: The address bar turns into the overview's bar
On an upright iPhone the page's bottom bar SHALL turn into the overview's bottom bar as the page shrinks, and back as it grows, as one bar. The address capsule SHALL narrow into the workspace switcher while the More button splits off its left end like a drop; the glass of back and forward SHALL become Settings, and without them Settings SHALL split off the capsule as well. The glass SHALL follow the page's position in both directions. The symbols and texts SHALL swap in about a quarter of a second at the point where letting go opens the overview, not in step with the finger; two texts SHALL never be readable at once. A + SHALL stay still, and the tabs count SHALL turn into +. Where the page's bar is at the top or its buttons are in the camera column, the page's bar SHALL fade instead.

Rejected: fading one bar over the other, because a page held part-way showed the address over the workspace's name and the arrow over the gear (owner, 2026-12-26). Rejected: content that follows the finger too, because a page held in the middle then showed an empty bar.

#### Scenario: Holding the page part-way
- **WHEN** the user drags the bar up slowly and holds the page part-way
- **THEN** the bar shows either the page's controls or the overview's, never both, on glass that is part-way between the two

#### Scenario: Called off
- **WHEN** the user drags the page up past the swap, then back down, and lets go
- **THEN** the drops flow back into the capsule, the address comes back, and the bar is as it was

#### Scenario: Opening a card
- **WHEN** the user taps a card
- **THEN** the overview's bar turns into the address bar while the page grows, with no jump as either bar takes over

#### Scenario: Tab without a back button
- **WHEN** the user goes to the overview from a page with nothing to go back to
- **THEN** both Settings and More split off the address capsule
