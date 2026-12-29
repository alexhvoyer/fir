# Spec Delta

## ADDED Requirements

### Requirement: Tab history on disk
Fir SHALL keep a tab's Back and Forward on disk only in the protected session file, only for regular tabs, and only while Remember History is on. Closing or archiving a tab SHALL remove it. Pages opened while Remember History was off SHALL NOT be written later.

#### Scenario: Private tab
- **WHEN** a private tab has visited several pages and the session is saved
- **THEN** neither the tab nor its pages are in the session file

#### Scenario: Remember History off
- **WHEN** Remember History is off and the session is saved
- **THEN** tabs are saved with their address only

#### Scenario: Pages opened in place while it was off
- **WHEN** the user turns Remember History off, a site changes pages in place, and the user turns it on again
- **THEN** those pages are not in the session file

### Requirement: Clearing history clears tab history on disk
Clearing History SHALL remove the saved Back and Forward of every tab used within the cleared time, and deleting one page there of every tab whose list holds it. Turning Remember History off and signing out SHALL do so for all tabs. An open tab's earlier pages SHALL NOT be written again.

#### Scenario: Clearing history
- **WHEN** the user clears All History and Fir is relaunched
- **THEN** every tab opens on its page with no Back or Forward

#### Scenario: Deleting one page
- **WHEN** the user deletes a page in History that is under Back in an open tab, and Fir is relaunched
- **THEN** the tab opens on its page with no Back or Forward

#### Scenario: Sign-out
- **WHEN** the user signs out of the Mozilla account and Fir is relaunched
- **THEN** History is empty and no tab has a Back from before the sign-out

### Requirement: Sent forms stay off the disk
A tab whose Back or Forward list holds a sent form SHALL be saved with its address only, because WebKit keeps the form's fields, passwords included, with the entry.

#### Scenario: Password form without a redirect
- **WHEN** the user signs in on a site that answers the form itself, and the session is saved
- **THEN** the password is not in the session file, and after a relaunch the tab opens on its address with no Back

#### Scenario: Sign-in answered with a redirect
- **WHEN** the user signs in on a site that redirects after the form, and the session is saved
- **THEN** the tab's Back and Forward are saved, and the password is not in the file
