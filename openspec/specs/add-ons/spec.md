# add-ons Specification

## Purpose
Fir runs Firefox add-ons from addons.mozilla.org on WebKit's extension API, adapting them where WebKit differs from Firefox. Users manage each add-on from Settings and from the page menu: switch it on or off, open its settings, allow or deny it per site, and place it in the page menu or the address bar. Support is experimental, and add-ons never reach private tabs.

## Requirements

### Requirement: Install with a permissions prompt
Settings > Extensions SHALL install an add-on from an addons.mozilla.org link or slug. Before installing, Fir SHALL show a dialog naming the sites the add-on can read and change and its notable extra permissions (such as seeing the addresses of open tabs). Cancel SHALL install nothing. The permissions the add-on requests SHALL be granted whole on install. The Extensions footer SHALL call the support experimental and say add-ons are not available in private tabs. Installing an add-on that is already installed SHALL replace it and keep its data, settings and denied sites. Fir does not update add-ons by itself.

#### Scenario: Permissions named before install
- **WHEN** the user installs Privacy Badger (`privacy-badger17`)
- **THEN** the dialog lists "See the addresses of your open tabs" and "See the pages you open as they load" under "It will also be able to:"

#### Scenario: Cancel
- **WHEN** the user taps Cancel in the install dialog
- **THEN** nothing is installed and the unpacked files are removed

#### Scenario: Installing a newer version
- **WHEN** the user installs an add-on that is already in the list
- **THEN** the list still has one row for it, with its data and its denied sites

### Requirement: Add-on pages open in a sheet
An add-on's own `webkit-extension://` pages (options, welcome, pages it opens with `tabs.create` or `runtime.openOptionsPage`) SHALL open in a sheet whose web view is built from the add-on's own web view configuration. A tab SHALL silently cancel any navigation to the `webkit-extension` scheme. An open popup SHALL close before the sheet opens. The page's alerts, confirmations and prompts SHALL show as system alerts named after the add-on.

Rejected: loading add-on pages in tabs, including making the scheme wait until add-ons have loaded at launch, because a tab's web view cannot load them (NSURLError -1008).

#### Scenario: Settings in a sheet
- **WHEN** the user opens Settings > Extensions > an add-on > Extension Settings
- **THEN** the add-on's options page opens in a sheet with its name as the title and a Done button

#### Scenario: Scheme in a tab
- **WHEN** a page in a tab navigates to a `webkit-extension://` address
- **THEN** the navigation is cancelled and the tab stays where it was

### Requirement: The page sheet is confined to its add-on
The add-on page sheet SHALL load only its own add-on's scheme and host. An http or https link out of it SHALL close the sheet and open in a tab, where HTTPS-Only, content blocking and the address bar apply; any other target SHALL be dropped. The sheet SHALL deny camera and microphone.

#### Scenario: Link out of add-on settings
- **WHEN** the user taps a web link on an add-on's settings page
- **THEN** the sheet closes and the link opens in a tab

### Requirement: The page sheet stands in as the add-on's tab
When an add-on opens its own page with `tabs.create`, Fir SHALL return a tab that stands for the sheet. Only the owning add-on SHALL see that tab, its address, title and web view, and closing the tab from the add-on SHALL close the sheet.

#### Scenario: Userscript install page
- **WHEN** Tampermonkey is installed and the user opens a `.user.js` link
- **THEN** its install page shows in one sheet with the script and Install, and Install closes the sheet

### Requirement: Per-add-on settings page
Each add-on SHALL have a page, reached from Settings > Extensions and from the page menu, with: an Enabled switch, a Show in Page Menu switch, Extension Settings (the add-on's options page, or its popup when it has no options page), the add-on's reported problems folded away, and Remove. Enabling, disabling and removing SHALL take effect without restarting Fir. Remove SHALL also delete the add-on's stored data. An add-on that fails to load SHALL stay in the saved list until the user removes it.

Rejected: showing the add-on's raw error list in red in the add-on list, because most entries are harmless runtime noise.

#### Scenario: Add-on without an options page
- **WHEN** the user taps Extension Settings for Dark Reader, which has no options page
- **THEN** Dark Reader's popup opens

#### Scenario: Reported problems
- **WHEN** an add-on has reported errors
- **THEN** its page shows a folded "Reported Problems" group in secondary text, not a red list

### Requirement: Extensions page in the page menu
In a regular tab with at least one add-on installed, the page menu SHALL offer Extensions, a page pushed inside the page sheet that lists every add-on, switched-off ones included. Each row SHALL open the same add-on page as in Settings, with an Open button for add-ons that have a settings page. With the last add-on removed it SHALL show No Extensions.

Rejected: a nested menu of add-ons in the page menu, because testers did not find each add-on's settings there; the popup being one tap deeper is the accepted cost.

#### Scenario: Browse add-ons from a page
- **WHEN** the user opens the page menu and taps Extensions
- **THEN** every installed add-on is listed, and Back or a swipe back returns to the menu

### Requirement: Per-site switch
On the add-on page opened from the page sheet, Fir SHALL show "Allow on <site>" for the current site when the add-on can reach it or is denied there. Turning it off SHALL deny the add-on on the site and its www host, outranking the access granted at install, and reload the page; other sites SHALL be unaffected and the denial SHALL survive a relaunch. Allowing again SHALL restore the grant when the add-on asked for exactly that site. In Settings the add-on page SHALL list denied sites under "Off on These Sites", each with a swipe to Allow.

Rejected: switches for each site inside the Off on These Sites list; a swipe to Allow is used instead.

#### Scenario: Turn an add-on off for one site
- **WHEN** Dark Reader is on and the user turns off "Allow on info.cern.ch" on its page in the sheet
- **THEN** the page reloads light, other sites stay dark, and info.cern.ch stays light after a relaunch

#### Scenario: Allow again from Settings
- **WHEN** the user swipes info.cern.ch to Allow under Settings > Extensions > Dark Reader > Off on These Sites
- **THEN** Dark Reader runs on info.cern.ch again

### Requirement: Add-on rows in the page menu
When Show in Page Menu is on for an enabled add-on, the page menu SHALL show a row with the add-on's own icon above Extensions. A tap SHALL close the menu and then open the add-on's popup. The row SHALL persist across relaunches and SHALL be hidden while the add-on is off and in private tabs.

#### Scenario: Two-tap popup
- **WHEN** Show in Page Menu is on for Obsidian Web Clipper and the user taps its row in the page menu
- **THEN** the menu closes and the add-on's popup opens, a few seconds later if the add-on was idle (WebKit restarts its background page first)

### Requirement: Add-ons as address bar buttons
Settings > General > Address Bar Buttons SHALL list enabled add-ons in an Extensions section. An added add-on SHALL join the same ordered list as the built-in buttons, count one toward the limit of three, show its icon in the bar in the list's order, and open its popup on tap. While Back and Forward are shown only the last button SHALL stay, as for built-in buttons. A removed add-on SHALL drop out of the bar, and add-on buttons SHALL never show in private tabs.

Rejected: counting an add-on button as two toward the limit, because it is as wide as the other buttons.
Rejected: reusing the Show in Page Menu switch to place add-ons in the bar, because it bypassed the limit of three.

#### Scenario: Add an add-on button
- **WHEN** the user adds an enabled add-on under Address Bar Buttons > Extensions
- **THEN** it counts toward the three like any button, shows its icon in the bar, and a tap opens its popup

#### Scenario: Private tab
- **WHEN** a private tab is in front
- **THEN** no add-on button shows in the bar

### Requirement: Firefox add-ons are adapted to WebKit
Fir SHALL rewrite a Firefox add-on's files at install, and once more for installed add-ons whenever the adaptation version changes, without adding permissions. The adaptation SHALL: make a Manifest V2 background non-persistent (iOS runs only non-persistent backgrounds); load stand-ins for Firefox APIs WebKit lacks (`notifications`, `storage.managed`, `runtime.getBrowserInfo`, `contentScripts.register`) before the add-on's own background code; rewrite `moz-extension:` to `webkit-extension:` in scripts and pages; drop an empty `content_scripts` list. Shims SHALL only be inserted into a background page inside the add-on's own folder.

#### Scenario: Add-on installed before an adaptation existed
- **WHEN** Fir launches with an add-on whose adaptation marker is missing or older
- **THEN** the add-on's files are adapted once, off the main thread, and it loads as before if adapting fails

### Requirement: Add-on-specific fixes are keyed on the add-on's id
A fix for one add-on SHALL apply only to the add-on with that Firefox (gecko) id; general fixes SHALL stay generic. For Tampermonkey (`firefox@tampermonkey.net`) Fir SHALL switch its default script mode from userscripts to content, because WebKit has no `userScripts` API. Its scripts therefore run in the content world, so scripts that need the page world may behave differently.

#### Scenario: Userscript runs and respects the site switch
- **WHEN** a Tampermonkey script matching a page is installed
- **THEN** it runs once on the matching page, and does not run there after Tampermonkey is turned off for that site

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

### Requirement: Background tabs stay behind the page
A tab an add-on opens with `active: false` SHALL open behind the page in front. While Private is on screen, every tab an add-on opens SHALL do so, and an add-on SHALL NOT bring a tab to the front.

#### Scenario: Tab opened while Private shows
- **WHEN** an add-on opens a tab while a private tab is in front
- **THEN** the private tab stays in front and the new tab waits among the regular ones
