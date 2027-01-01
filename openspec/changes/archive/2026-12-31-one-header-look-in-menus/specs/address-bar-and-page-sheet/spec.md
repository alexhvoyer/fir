## MODIFIED Requirements

### Requirement: Page sheet top detent fits its content
On iPhone the page sheet SHALL offer a medium detent and a top detent fitted to the measured content height (capped at 90% of the screen, only ever growing). The list SHALL scroll only where the sheet cannot grow further: at the top detent when the content is taller than the cap, and where the sheet has a single height (the card on iPad, an iPhone on its side). With VoiceOver on it SHALL scroll at every height. Otherwise, at the medium detent every swipe up SHALL raise the sheet and never scroll the list. When the sheet is lowered, its list SHALL return to the start. On iPad in regular width it SHALL use the large detent only.

Rejected: `.large` on iPhone, because at full height iOS swaps the glass for an opaque background in one frame and the controls change colour.
Rejected: `.fraction(0.9)`, because the content was taller and scrolled under the header.
Rejected: a list that scrolls at every height, because a swipe up sometimes scrolled it and sometimes raised the sheet (owner, 2026-12-31).
Rejected: one fixed height, because the medium height keeps the page in view.
Rejected: disabling scroll only at the top detent, because the swipe that reached the top had already scrolled the list, leaving it frozen half under the header.
Rejected: `.presentationContentInteraction(.resizes)`, because the list scrolled before the sheet moved and the sheet edge then jumped.

#### Scenario: Swipe the sheet up
- **WHEN** the user drags the page sheet from medium to the top
- **THEN** the sheet follows the finger, stops at the height that shows all rows, keeps its glass, and the list does not scroll under the header

#### Scenario: Content grows
- **WHEN** a row is added to the page sheet (for example an add-on shown in the page menu)
- **THEN** the top detent grows to fit it without code changes

#### Scenario: Content taller than the cap
- **WHEN** the content exceeds 90% of the screen (small screen, large text)
- **THEN** a swipe up from medium raises the sheet to the cap with the list at its start, and only the next one scrolls the list

#### Scenario: Lower a scrolled sheet
- **WHEN** the list is scrolled at the top detent and the user drags the sheet down by its header to medium
- **THEN** the list goes back to its start, and the next swipe up raises the sheet again

#### Scenario: Single height
- **WHEN** the page sheet is open on iPad or on an iPhone on its side
- **THEN** the list scrolls to its last row

#### Scenario: Fold or unfold with the sheet raised
- **WHEN** the page sheet is at its top detent on an iPhone Duo and the user opens or closes the phone
- **THEN** the sheet still counts as raised, and a list taller than the new cap scrolls to its last row
