# Spec Delta

## ADDED Requirements

### Requirement: Install warns about request blocking
When an add-on asks for `webRequestBlocking`, the install dialog SHALL end with a line saying Fir can't block or change network requests, so parts of the add-on won't work. WebKit has no `webRequest`, so such add-ons start but cannot block, redirect or rewrite requests.

#### Scenario: Blocking add-on
- **WHEN** the user installs ClearURLs (`clearurls`), which asks for `webRequestBlocking`
- **THEN** the dialog ends with "Fir can't block or change network requests, so parts of this add-on won't work."

#### Scenario: Add-on without request blocking
- **WHEN** the user installs Dark Reader
- **THEN** the dialog has no such line

### Requirement: Firefox startup checks are answered as Firefox does
Fir SHALL load two more stand-ins before an add-on's background code: when WebKit has no `browser.webRequest`, an inert one whose listeners never fire and whose `On*Options` lists are empty; and a `permissions.contains` that answers false for a permission WebKit doesn't know instead of throwing. Neither SHALL grant anything or change the add-on's permissions.

#### Scenario: Violentmonkey runs userscripts
- **WHEN** Violentmonkey is installed and a script is added from its dashboard with Install from URL
- **THEN** the script runs on its matching page, and does not run there once Violentmonkey is off

#### Scenario: Userscript links in Violentmonkey
- **WHEN** a `.user.js` link is opened in a tab with only Violentmonkey on
- **THEN** the script shows as text, because Violentmonkey catches these links through `webRequest`
