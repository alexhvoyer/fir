# search-and-new-tab Specification

## Purpose
How the user starts a new tab and searches or types an address: either a search sheet over the current screen, or a Safari-like start page in a tab of its own with the address edited in the bar. It also covers the start page's rows, search engines and their keywords, and how the search sheet opens, recedes the screen and closes.

## Requirements

### Requirement: Two new-tab styles
Fir SHALL offer two new-tab styles, Search Sheet (the default) and Start Page. The user SHALL pick one on the onboarding "New tabs" page, which shows a sketched phone for each, and SHALL be able to change it in Settings > Tabs > New Tab.

Rejected: offering only the search sheet, because some users prefer a Safari-like start page; the owner chose to keep both and let the user pick.

#### Scenario: Pick in onboarding
- **WHEN** the user taps Start Page on the onboarding "New tabs" page and finishes onboarding
- **THEN** Settings > Tabs > New Tab shows Start Page and new tabs open as start pages

#### Scenario: Default
- **WHEN** the user skips onboarding on a fresh install
- **THEN** new tabs open the search sheet

### Requirement: Search Sheet style opens search at once
In Search Sheet style, a new-tab request (+, the tab menu, a swipe past the last tab) SHALL open search with the keyboard up: the search panel on an upright iPhone, the search sheet elsewhere. A blank tab SHALL show only the sprig, and arriving on one SHALL bring search up; a dismissed search SHALL stay down so the deck and settings stay reachable.

#### Scenario: Swipe past the last tab
- **WHEN** Search Sheet style is on and the user swipes the bar past the last tab and lets go
- **THEN** search opens for a new tab

### Requirement: Start Page style opens a blank tab
In Start Page style, + and the tab menu's New Tab SHALL open a blank tab showing the start page, with no keyboard. From the tab overview the new tab SHALL grow out of the front card's place; from a page it SHALL slide in from the right as a swipe past the last tab does, also when the current tab is not the last. With Reduce Motion it SHALL appear at once. A swipe past the last tab SHALL add the tab only when released; a swipe called off SHALL add none.

Rejected: showing the new tab at once from a page, because it read as a cut; the owner chose the slide over growing from + or going through the deck.
Rejected: sliding in a stand-in capsule and creating the tab on landing, because its bar stayed compact and jumped wide at the end.

#### Scenario: Plus on a page
- **WHEN** Start Page style is on, a page is shown and the user taps + (corner button set to New Tab, or the page menu)
- **THEN** the new start page slides in from the right and its bar grows from the compact capsule to full width as it lands

#### Scenario: Swipe called off
- **WHEN** the user swipes the bar past the last tab and calls the swipe off
- **THEN** no tab is added

### Requirement: Start page in a blank tab
In Start Page style a blank tab SHALL show the full start page, including Frequently Visited even when signed in to Zen (the search sheet hides that row when Zen workspaces are present). A site picked on it SHALL load in that blank tab. Picking a pin or tile whose tab is already open SHALL go to that tab, and the blank tab SHALL be discarded with nothing to undo. A private tab's start page SHALL show no history or frequent sites, only a one-line Private Browsing note. Cards and transitions SHALL draw the start page laid out at screen size, scaled down, at the tab's own scroll position, so card and page match. Deleting or clearing history, sign-out included, SHALL update Frequently Visited and Recently Visited on an open start page at once.

Rejected: restoring the copy's scroll position with `ScrollPosition` or `scrollTo(y:)`, because SwiftUI dropped a position set before first layout; copies draw their content shifted instead.

#### Scenario: Tile on a blank tab
- **WHEN** the user taps a Frequently Visited tile on a blank tab's start page
- **THEN** the site loads in that same tab

#### Scenario: Open pin from a blank tab
- **WHEN** the user picks a local pin on a blank tab's start page
- **THEN** the pin's tab is shown and the blank tab is gone, with no undo capsule

#### Scenario: Lift a scrolled start page
- **WHEN** the user scrolls a blank tab's start page and lifts it into the tab overview
- **THEN** the card shows the same part of the start page, with no jump to the top

### Requirement: Start page rows are switched from Edit
The start page, and the search sheet that shows the same start page, SHALL end with an Edit button that opens a medium sheet with switches for Bookmarks, Frequently Visited and Recently Visited. Edit SHALL always show, so a page with every row hidden still has a way back. Settings > Tabs SHALL keep an "On the Start Page" section with the same switches, kept in step.

Rejected: a "..." Hide menu on each row heading, and removing the Settings > Tabs switches; the owner chose Edit plus the Settings section.

#### Scenario: Hide every row
- **WHEN** the user turns off all three rows from Edit
- **THEN** the rows disappear, Edit still shows, and Settings > Tabs shows the same three switches off

### Requirement: Address edited in the bar in Start Page style
In Start Page style, wherever the address bar sits at the bottom of the screen, tapping the address SHALL put the search field in the bar's place with no sheet, the keyboard rising at once, and Cancel where the tabs button was. Where the bar sits at the top (iPhone on its side, iPad) Fir SHALL use the search sheet, and turning the phone with the field in the bar SHALL move the search into the sheet, never both at once. Search Sheet style SHALL edit the address in its own search, the panel or the sheet. New-tab requests from outside the bar (Command-T, the New Private Tab quick action, the Search and New Private Tab controls) SHALL open Search Sheet style's search, the panel on an upright iPhone; the New Tab control and quick action follow the New Tab style instead.

Rejected: making Search Sheet style edit in the bar as well, because the owner wants both styles kept distinct.
Rejected: drawing the field inside the page view, because that view ignores the keyboard and the field sat under it.

#### Scenario: Tap the address
- **WHEN** Start Page style is on, the phone is upright and the user taps the address
- **THEN** the field takes the bar's place, rides up on the keyboard, and no sheet appears

#### Scenario: Turn the phone
- **WHEN** the field is in the bar and the user turns the phone on its side
- **THEN** the search moves into the sheet

### Requirement: Closing the search in the bar
The search in the bar SHALL close on Cancel, Return, putting the keyboard away, a tile or Go giving a blank tab an address, and a change of the selected tab (the last at once). On closing, the keyboard SHALL carry the field down to the bar's place before the field is swapped for the bar in one frame; with a hardware keyboard a short fallback SHALL end it. When it was opened over a page, on the way down the magnifier SHALL turn into the menu icon and the address into the host where the bar shows it, the Cancel cross SHALL turn into the tab count, and the bar's other buttons SHALL fade in after the landing. While the field rides down, a tap on it SHALL NOT bring the keyboard back, and the content behind SHALL NOT move.

Rejected: removing the field at once on close, because field and keyboard vanished in one frame.
Rejected: cross-fading the landed field and the bar, because two glasses showed at once as a blink.
Rejected: blocking touches during the ride by turning off hit testing on the view that holds the start page's scroll view, because that re-parents the view inside the keyboard animation and the content dropped and slid back; a clear overlay takes the touches instead.

#### Scenario: Cancel over a page
- **WHEN** the user taps the address on a page in Start Page style, then Cancel
- **THEN** the field rides down with the keyboard, its address turns into the host and the cross into the tab count, and the bar's buttons fade in after it lands

#### Scenario: Tap during the ride
- **WHEN** the user taps Cancel and then taps the field as it rides down
- **THEN** the search still closes

### Requirement: Search over a blank tab's own start page
Searching over a blank tab in Start Page style SHALL let the tab's own start page show behind the field, with its tiles opening in the tab, and SHALL NOT repeat the start page in the search; a sheet opened over such a tab SHALL show only the field and its results.

#### Scenario: Field over a blank tab
- **WHEN** the user taps the address of a blank tab in Start Page style
- **THEN** the tab's start page stays visible behind the field and a tile on it opens in that tab

### Requirement: Paste and Go
When the clipboard holds text or a link, the empty search field and a blank tab's bar SHALL show a paste button that opens the pasted address or searches the pasted text. It SHALL be the system paste control, so no "Allow Paste" prompt appears, and SHALL never show a blank grey square for a frame.

Rejected: a tap gesture on the whole address capsule, because it swallowed the system paste control's touch; the capsule's tap applies only to the collapsed pill.

#### Scenario: Paste into a new tab
- **WHEN** text is on the clipboard and the user taps the paste button in a blank tab's bar
- **THEN** that text loads in the tab, with no paste permission prompt

### Requirement: New-tab search keeps its workspace
A new-tab search SHALL open its page in the workspace that was current when the search was asked for (for example Private from New Private Tab), even after the keyboard hides and the sheet closes. A request while the sheet is up SHALL switch the open sheet in place. Opening a page from search SHALL replace a blank, unpinned front tab of the same workspace rather than leave it beside the page.

Rejected: reading the current workspace when the search commits, because hiding the keyboard closes the sheet and resets the workspace first, so Return lost Private.
Rejected: capturing the workspace when the search view appears, because a quick action arriving while the sheet is open would keep the old one.

#### Scenario: Private tab from a page with Return
- **WHEN** on a regular page the user long-presses the tabs button, picks New Private Tab, types an address and presses Return
- **THEN** the page opens in a private tab

### Requirement: Screen recedes behind the search sheet
When the search sheet opens over a page, the screen behind it SHALL step back: scaled down about its bottom edge with rounded corners, on black, as a Core Animation spring. The search panel SHALL recede the page the same way, as a snapshot under the panel. It SHALL NOT recede with Reduce Motion, after a swipe to a new tab, or for the search in the bar. It SHALL return when the sheet starts to leave, and during a swipe down it SHALL follow the finger. UIKit recedes the presenter only for a full-height sheet, so this is a custom effect.

Rejected: SwiftUI `scaleEffect` and `clipShape` on the page, because the animation runs on the main thread while it builds the sheet and keyboard, and the open dropped frames on a phone.

#### Scenario: Open search over a page
- **WHEN** Reduce Motion is off and the user opens the search sheet over a page on an iPad
- **THEN** the page shrinks back with rounded corners behind the sheet and returns when it closes

#### Scenario: Reduce Motion
- **WHEN** Reduce Motion is on and the search sheet opens
- **THEN** the screen behind does not recede

#### Scenario: Panel
- **WHEN** the search panel opens over a page on an upright iPhone
- **THEN** the page steps back behind it, dimmed, follows a drag down on the panel, and returns as the panel closes

### Requirement: Search sheet swipe can be called off
Dragging the search sheet down SHALL keep the keyboard where it is while a finger is on the sheet, and the receded page SHALL follow the finger. A drag called off SHALL leave the sheet, keyboard and page as they were. A committed swipe, or any other close, SHALL take the keyboard down with the sheet. Putting the keyboard away without a drag SHALL close the sheet with it.

Rejected: closing the sheet whenever the keyboard starts to hide, because the page snapped back on the first frame and the close could not be called off.
Rejected: letting the keyboard drop during the drag and raising it again on call-off, because the bounce down and up looked crooked.

#### Scenario: Call off a swipe
- **WHEN** the user drags the search sheet halfway down and lets it settle back
- **THEN** the keyboard never leaves and the page behind returns to its receded place

### Requirement: Address search sheet grows out of the bar's glass
Where the search sheet is used, the search sheet for editing the address SHALL zoom out of the address capsule's glass and shrink back into it, glass to glass, in light and dark mode and on light and dark pages alike. The page menu SHALL do the same on every device. With Reduce Motion they SHALL slide up as plain sheets. The bar's capsules SHALL NOT sit in a glass effect container, and the zoom source SHALL be the glass itself.

Rejected: a glass effect container around the current and neighbour capsules, because the zoom source then had to sit inside the glass and UIKit filled the closing morph with black in dark mode; the cost is that a swipe neighbour no longer merges liquidly with the capsule.
Rejected: adding the container only while swiping, because inserting it re-rendered the glass and the capsule washed out.
Rejected: sliding the sheet when the page and app shades differ, and giving the sheet the page's colour scheme, because neither removed the black and the root cause was the container.

#### Scenario: Dark mode on a light page
- **WHEN** the system is in dark mode, a light page is shown, and the user opens and closes the page menu
- **THEN** the sheet grows out of the bar's glass and melts back into it with no black capsule

### Requirement: Search engines are one list with keywords
Settings > Search SHALL hold one list of engines: built-in DuckDuckGo (d), Google (g), Bing (b) and Wikipedia (wiki) with keywords on, Startpage (sp), Kagi (k) and YouTube (yt) with keywords off, plus engines the user adds as `%s` addresses. Any engine in the list SHALL be selectable as the default. Built-in engines SHALL keep only the user's keyword and on/off choice and take their name and address from the app, so Wikipedia follows the system language. Deleting the default engine SHALL make DuckDuckGo the default. A custom address saved before the list existed SHALL appear in it. A plus sign in the query SHALL reach the engine as a plus sign.

Rejected: two lists (default engines and keyword engines), because they overlapped; the owner chose one list.
Rejected: persisting built-in engines' templates, because fixes and the system language would not reach saved lists.

#### Scenario: Added engine as default
- **WHEN** the user adds an engine `https://oceanhero.today/web?q=%s` with keyword `oh` and makes it the default
- **THEN** typed searches go to it, and deleting it makes DuckDuckGo the default again

### Requirement: Keyword search in the field
Typing an enabled keyword followed by a space SHALL turn it into a chip in place of the magnifier, with the field left for the query, as long as that engine's address is valid. Keywords SHALL be checked before address detection, so `g example.com` searches Google. Tapping the chip SHALL put the keyword back as text and turn keyword parsing off until the field is cleared, so the text goes to the default engine. Under a chip, the chip's built-in engine SHALL give suggestions; added engines give none, and history, bookmarks and address completion SHALL be off. Spotlight and Shortcuts input SHALL always be searched with the default engine, never parsed for keywords or opened as an address.

Rejected: a dot as the chip's trigger; the owner chose the space.
Rejected: removing the chip with Backspace, because it needs a UIKit text field.

#### Scenario: Wikipedia chip
- **WHEN** the user types `wiki` and a space, then `fir`
- **THEN** a Wikipedia chip shows, the field reads "fir", Wikipedia suggestions show, and Go opens Wikipedia's search for fir

#### Scenario: Chip removed
- **WHEN** the user types `b 52 bomber`, a Bing chip appears, and the user taps the chip
- **THEN** the field reads `b 52 bomber` and Go searches the default engine for it

#### Scenario: Keyword off
- **WHEN** YouTube's Quick Search is off and the user types `yt fir`
- **THEN** no chip appears and the text is searched with the default engine

### Requirement: Picking an open tab from search or the start page
Picking a tile or pin whose tab is already open, in the search sheet, the search in the bar or a blank tab's start page, SHALL go to that tab with a motion rather than a cut. An open essential SHALL grow out of the tile it was picked by; over the search sheet its picture SHALL grow over the sheet while the keyboard goes down, a second tap during the grow SHALL do nothing, and the sheet SHALL be gone underneath. A pin, which has no tile frame, SHALL slide in from the right unless its tab comes earlier in the bar. A blank tab it was picked on SHALL be closed once the other tab shows. With Reduce Motion the switch SHALL be at once. In a private tab's start page an essential SHALL open privately instead of going to the regular tab.

Rejected: having the tab rise from below, because it reads as a modal sheet rather than a tab switch; the owner chose growing from the tile.
Rejected: letting the sheet leave first and then growing the page, because the page grew out of empty space.

#### Scenario: Essential over the search sheet
- **WHEN** an essential's tab is open and the user picks that essential in the search sheet over another page
- **THEN** the tab grows out of the tile over the sheet, the keyboard goes down, and the sheet is gone underneath

#### Scenario: Open pin from a blank start page
- **WHEN** a local pin's tab is open and the user picks it on a blank tab's start page
- **THEN** the pin's tab slides in and the blank tab is closed

### Requirement: Search panel over the keyboard
On an upright iPhone, Search Sheet style SHALL show search as a panel that rises with the keyboard, not as a sheet. The field SHALL sit right above the keyboard. Above it, the panel SHALL hold what the search sheet showed: the start page rows when the field is empty, and results as the user types, scrolling within one fixed height that never grows. Over a page, the page SHALL step back behind the panel, dimmed, as behind the search sheet. The panel SHALL close on Cancel, a tap on the dimmed page, a drag down on the field, a drag down on its content from the content's top (a drag down elsewhere scrolls the content), putting the keyboard away, and on opening a result or tile. On closing, the panel SHALL go down with the keyboard. iPad and an iPhone on its side SHALL keep the search sheet. On the phone, the panel SHALL appear without the main-thread stall that the sheet causes, measured with FrameMeter against the sheet on the same build. Edit, Show All and Sign In inside the search SHALL open over it, and closing them SHALL return to it.

Rejected: keeping the sheet and speeding it up, because keyboard prewarming and a lazy results list did not help (2026-11-04), and the 2026-11-10 phone pass found the remaining time in the sheet presentation and the keyboard.
Rejected: growing the panel to the full screen on a pull up, because it could not then be swiped down closed (owner, 2026-12-18). Leaving the page in place was dropped the same day: the owner wanted the recede back.

#### Scenario: New tab from the bar
- **WHEN** Search Sheet style is on, the phone is upright and the user taps +
- **THEN** the panel and the keyboard rise together, the field sits above the keyboard, and the start page rows show above it

#### Scenario: Close by tapping the page
- **WHEN** the panel is up and the user taps the dimmed page above it
- **THEN** the panel goes down with the keyboard and the page is as it was

#### Scenario: Drag called off
- **WHEN** the user drags the panel partway down and lets it go back
- **THEN** the panel and the keyboard stay where they were

#### Scenario: Turn the phone
- **WHEN** the panel is up and the user turns the phone on its side
- **THEN** the search moves into the sheet, never both at once

#### Scenario: Intelligence Search from the panel
- **WHEN** the user starts an Intelligence Search from the panel
- **THEN** the panel closes and Intelligence Search opens as it does after the sheet today

### Requirement: Search opened by the launch
With Open Search at Launch on, Fir SHALL show the page as soon as it is drawn and open search over it, never over black. The panel SHALL rise with the keyboard, or after 0.8 seconds when none shows. No picture of the screen SHALL be taken while Fir is locked.

Rejected: opening search after the first frame (the keyboard came later too); building the deck after the launch (0.05 s, and a page lifted at once had none).

#### Scenario: Cold launch on a page
- **WHEN** Open Search at Launch is on, the last tab shows a page and Fir is launched cold
- **THEN** the page appears first, then search and the keyboard rise together over it and the page steps back, dimmed

#### Scenario: Page changed behind search
- **WHEN** the page reloads differently from its saved picture while search is open, and search is closed
- **THEN** the picture fades into the page, with no jump in one frame

#### Scenario: Hardware keyboard
- **WHEN** the same launch happens with a hardware keyboard and no on-screen one
- **THEN** the panel rises within a second

#### Scenario: Locked launch
- **WHEN** Lock Fir is also on and the user unlocks after the launch
- **THEN** the page is behind search, not a picture of the lock

### Requirement: Search by voice
While listening, the search sheet SHALL show that it listens and offer a way to stop, and the words SHALL appear in the field as they are recognized. After a pause in speech the field's text SHALL open as if Go was pressed. Typing, stopping or closing the sheet SHALL end listening and open nothing.

#### Scenario: Spoken search
- **WHEN** the user speaks a query and then pauses
- **THEN** the words are in the field and the search opens

#### Scenario: Nothing said
- **WHEN** the sheet listens and the user says nothing
- **THEN** listening ends, the keyboard stays up and nothing opens

#### Scenario: Called off
- **WHEN** the user types or taps stop while speaking
- **THEN** listening ends, the words so far stay in the field and nothing opens

### Requirement: Voice search language and refused microphone
The language SHALL be the keyboard's, also when the keyboard is switched before the first word. When the language cannot be recognized on the device, the field SHALL say why it is not listening and stay usable with the keyboard. When the microphone is refused, Fir SHALL say how to allow it and offer to type instead.

#### Scenario: Keyboard in another language
- **WHEN** the user has a Russian keyboard up as listening starts
- **THEN** Russian speech is recognized

#### Scenario: Microphone refused
- **WHEN** the user has refused Fir the microphone
- **THEN** Fir says how to allow it, with a button to Settings and one that opens the search sheet for typing

### Requirement: Completed addresses can be refused
While the user types, Fir SHALL complete the address of a visited site in the field. Deleting a letter or typing a space SHALL drop the completion until the user types on, so Return searches what was typed. `localhost`, with a port or not, IP addresses and names such as `example.com` SHALL open as addresses; other text with a dot, such as `3.14`, `hello...` or an email address, SHALL be searched.

#### Scenario: Searching a site's first letters
- **WHEN** the user visited a news site, types "news" and a space, and taps Go
- **THEN** Fir searches for "news"
