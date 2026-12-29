# Spec Delta

## MODIFIED Requirements

### Requirement: An unloaded tab comes back as it was left
Opening a tab unloaded by Unload Other Tabs SHALL load its page again with the Back and Forward history it had, also after Fir has been relaunched.

Rejected: reloading the page only, because the owner wants an unloaded tab to come back as it was left.

#### Scenario: Back after reloading
- **WHEN** the user opens a tab that was unloaded after visiting three pages in it
- **THEN** its last page loads again and Back leads to the two pages before it

#### Scenario: Address before the restored page commits
- **WHEN** an unloaded tab is opened and its page has not committed yet
- **THEN** the bar shows the address the tab had when it was unloaded, as a restored tab does
