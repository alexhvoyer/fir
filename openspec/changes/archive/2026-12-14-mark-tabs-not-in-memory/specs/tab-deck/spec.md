## ADDED Requirements

### Requirement: Cards mark tabs whose page is not in memory
A tab that has an address but no page in memory SHALL show a `moon.zzz` symbol after its title, on its card in the deck and on its cell in the grid. The symbol SHALL go once the tab holds its page again. A tab without an address SHALL NOT show it.

Rejected: marking only tabs unloaded by Unload Other Tabs or Unload Tab, because restored tabs reload when opened too, and the owner wants every such tab marked.

#### Scenario: After Unload Other Tabs
- **WHEN** the user picks Unload Other Tabs and opens the deck
- **THEN** every card except the one in front shows the moon after its title

#### Scenario: After a relaunch
- **WHEN** Fir relaunches with several tabs and the user opens the deck
- **THEN** every card except the tab in front shows the moon

#### Scenario: Opening a marked tab
- **WHEN** the user opens a card that shows the moon and returns to the deck
- **THEN** that card no longer shows it

#### Scenario: Blank tab
- **WHEN** a new tab has no address yet
- **THEN** its card shows no moon
