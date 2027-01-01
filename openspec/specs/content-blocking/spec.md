# content-blocking Specification

## Purpose
Fir blocks ads, trackers, cookie pop-ups and annoyances by compiling Adblock Plus filter lists into WebKit content rule lists. Users pick lists from a catalog, add their own lists by address, and turn blocking off per site. A list that fails or is hostile must never break the others or the browser.

## Requirements

### Requirement: Catalog lists compile by group
Fir SHALL offer a catalog of filter lists in groups (ads, trackers, cookies, annoyances) plus regional ad lists, and SHALL compile each group into its own WebKit rule list of at most 150,000 rules, so one group's exceptions can undo only its own group's rules. On first launch EasyList, EasyPrivacy, the cookie list and the regional lists for the iPhone's languages SHALL be on.

#### Scenario: First launch in Russian
- **WHEN** Fir first launches on an iPhone with Russian among its languages
- **THEN** EasyList, EasyPrivacy, the cookie list and the regional lists covering Russian are on

### Requirement: Weekly refresh with cached rules first
Fir SHALL apply the compiled rules it already has at launch, then fetch the chosen lists again once they are more than a week old. Changes to the lists SHALL apply from the next page load. Fir SHALL keep each list's last download, so a switch in Filter Lists needs no network, and SHALL use it for a list that can't be fetched. A group whose chosen list never arrived SHALL be tried again as pages load, at most once a minute. Rules made by an earlier version of the converter SHALL keep blocking until the new ones are ready. When a catalog list fails to update or to take effect, the Filter Lists footer SHALL say so; an added list says so in its own row.

#### Scenario: Stale lists at launch
- **WHEN** Fir launches and the lists were last fetched over a week ago
- **THEN** pages are blocked with the cached rules while the lists download again

### Requirement: Blocking per site
The page menu SHALL offer Block Ads & Trackers for the current site. Turning it off SHALL reload that site without blocking, and other sites SHALL keep blocking. A tab opened by a page SHALL have rules of its own, so neither page's switch changes the other.

#### Scenario: Allow ads on one site
- **WHEN** the user turns off Block Ads & Trackers for a site in the page menu
- **THEN** the site reloads with its ads

### Requirement: Users add their own lists by https address
Filter Lists > Your Lists > Add List SHALL accept the https address of a list in Adblock Plus format and turn it on. Fir SHALL refuse an address that is not https, and a list already present (hosts compared without case, trailing slashes ignored, query included). An added list SHALL first be named by its file, or by its host when the address has a query, then by its "! Title:" header once fetched, with control and format characters removed. Its row SHALL show a toggle, its host and rule count, or its error in red; a swipe SHALL delete it. Added lists SHALL update weekly with the catalog.

#### Scenario: Add a list
- **WHEN** the user adds an https list address
- **THEN** the list appears under Your Lists with its own title and rule count, and the catalog lists keep working

#### Scenario: Plain http address
- **WHEN** the user adds an http list address
- **THEN** Fir shows an error asking for the full https address and adds nothing

### Requirement: Each added list compiles alone
Each added list SHALL compile into its own WebKit rule list, separate from the catalog groups, so a broken or huge list breaks nothing else and has the whole rule limit to itself. As the accepted cost, an added list's exceptions cannot undo catalog rules; the per-site switch covers that.

Rejected: merging added lists into a catalog group, because a foreign list's `@@` exceptions would unblock EasyList's rules, the group could pass WebKit's 150,000-rule cap, and one bad hiding selector would drop the whole group's element hiding.

#### Scenario: A list that fails
- **WHEN** one added list fails to compile
- **THEN** only its row shows the error, and the catalog lists and other added lists keep blocking

### Requirement: Filter list input is bounded
Fir SHALL treat every fetched list as untrusted input. Downloads SHALL be capped at 30 MB and stop as soon as they pass it, and SHALL use an ephemeral session so a list host cannot set cookies. An answer that is not a 2xx response or looks like a web page SHALL be rejected. An added list over 400,000 lines or 150,000 rules SHALL be refused as too large, and single lines over 32 KB SHALL be skipped.

#### Scenario: Oversized list
- **WHEN** an added list compiles to more than 150,000 rules
- **THEN** its row shows red text saying it has more rules than Safari's engine can take, and the list turns off

#### Scenario: Web page instead of a list
- **WHEN** a list address returns a web page or an error status
- **THEN** the list is not compiled from it and its row shows that a web page or an error came back

### Requirement: Only rules WebKit can run safely
The converter SHALL emit only three rule actions: block, hide an element (`css-display-none`), and ignore earlier rules for exceptions. It SHALL skip what WebKit cannot express rather than approximate it: uBlock scriptlets, procedural and extended selectors, regular-expression filters and unsupported options. When element hiding fails to compile, the list SHALL compile again with its network rules alone. A filter that names no resource type SHALL NOT block the page itself, so a tapped link that goes through a click tracker opens. An exception for pages (`$document`, `$elemhide`) SHALL cover only pages whose own address matches it. Styles for an element (`.ad { ... }`) SHALL be skipped.

#### Scenario: uBlock-only syntax
- **WHEN** an added list contains uBlock scriptlets or procedural filters
- **THEN** those lines are skipped and the rest of the list blocks

#### Scenario: Link through a click tracker
- **WHEN** the user taps a link whose address is on a tracker host the lists block
- **THEN** the link opens, while pictures and scripts from that host stay blocked on other pages

### Requirement: A failing added list turns off
An added list that has never compiled SHALL be switched off after its failure, so it is not downloaded again at every launch. If Fir closes while compiling an added list, not while downloading it, that list SHALL be off at the next launch, with a note to turn it on to try again.

#### Scenario: Fir closed during a build
- **WHEN** Fir is closed while compiling an added list and is launched again
- **THEN** that list is off and its row says Fir closed before it was ready

### Requirement: A page blocked by a filter list is not offered over HTTP
When a filter list blocks a page load, Fir SHALL show "A filter list blocked this page." and end any HTTPS-Only upgrade in progress, without offering the site over plain HTTP. Any failure outside the URL loading system SHALL also end the upgrade.

#### Scenario: List blocks an upgraded page
- **WHEN** HTTPS-Only upgrades a link and a filter list blocks the https page
- **THEN** Fir shows that a filter list blocked the page and does not offer plain HTTP
