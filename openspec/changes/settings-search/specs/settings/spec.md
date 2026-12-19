## ADDED Requirements

### Requirement: Search settings from the main page
The main Settings page SHALL have a system search field, placed where the system puts it (at the bottom on an iPhone, as in Lens). While a query is typed, the page SHALL list the settings that match it in place of its sections: switches, pickers and subpages, matched by their visible title and a few synonyms, case and diacritics ignored, each with the page it lives on as a second line. Tapping a result SHALL open that page as its own row in Settings does, so Back and the edge swipe return to the results, and clearing the query returns to the sections. A query that matches nothing SHALL show the system's no-results view. Results SHALL name settings only; the contents of History, Passwords, Downloads and add-ons are not searched.

Rejected for now: scrolling to and highlighting the matched row inside its page, to keep the first version small (owner may ask for it later).

#### Scenario: Finding a switch by its name
- **WHEN** the user types "haptics" in the settings search field
- **THEN** a result "Haptics" with the second line "General" shows, and tapping it opens the General page

#### Scenario: Finding a switch by a synonym
- **WHEN** the user types "vibration"
- **THEN** the "Haptics" result shows

#### Scenario: Back to the results
- **WHEN** the user opens a page from a result and swipes from the left edge
- **THEN** the results show again with the query kept, and Settings stays open

#### Scenario: Nothing matches
- **WHEN** the user types a word no setting contains
- **THEN** the system's no-results view shows the query

#### Scenario: Clearing the search
- **WHEN** the user clears the field or taps Cancel
- **THEN** the main page shows its sections as before
