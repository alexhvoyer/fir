# Regression checklist

Fir has almost no automated UI tests, so these checks are run by hand.

- Run **Smoke** before every TestFlight upload.
- After a change, run the sections it touches. The map below says which those are.
- When a bug is fixed, add a case for it under its area, marked **(was broken)**. That stops it coming back unseen.

Each case says where it needs to run:
- `sim`: the simulator is enough.
- `phone`: needs a real device (Face ID, feel, 120 Hz, the default-browser entitlement).

Tabs in a Zen workspace sync to the real account. Close tabs in tests only in Private or in this iPhone's tabs.

## Which sections to run

| Changed | Run |
| --- | --- |
| `BrowserView` transitions, swipes, bar | Page and bar, Swipes and lift, both tab overviews |
| `TabSwitcherView`, `TabGrid` | Both tab overviews, Workspaces |
| Sheets (`NewTabView`, `PageSheet`, settings) | Page and bar, Accessibility |
| Navigation, `BrowserModel`, links | Page and bar, Links in and out, Private and locks, then `fir-security-reviewer` |
| `FirShare`, `OpenInFir` | Links in and out, then `fir-security-reviewer` |
| Sync, `ZenSpaces`, `AccountService`, `Bookmarks` | Workspaces and sync |
| `PasswordAutofill`, `PasswordStore` | Passwords |
| `Extensions` | Add-ons |
| Onboarding, What's New, settings | Onboarding and settings |
| Sheets, `KeyCommands`, anything sized by the screen | iPad |
| Layout by screen shape, safe-area insets, the camera column | iPhone Duo and landscape |

## Smoke

`scripts/ui-tests.sh` runs steps 1 to 6 and 8, the start-page search in the bar, Undo of a blank tab, quick grid
closes with an early Undo and search opened by the launch, as `FirUITests`, on an erased simulator of its own with local test
pages. `scripts/testflight.sh` runs it before every upload, then `scripts/check-strings.sh`, which stops the
upload while any string lacks a translation: new strings reach the catalog untranslated, and testers saw them in
English. Step 7 needs a signed-in account, so it stays a manual
check on the signed-in simulator. Run the whole list by hand when a change touches what a test can't see: feel,
timing, sync.

1. Cold launch: the last page shows its snapshot, then goes live with no white flash.
2. Tap the address bar: search opens with the keyboard. Type a query and press Return: the page loads in the same
   workspace.
3. Swipe the bar left and right to switch tabs, then swipe up to the tab overview. Open a different tab from there.
4. Do step 3 once with Cards and once with Grid (Settings > Tabs > Tab Overview).
5. Open the page menu, then close it. Lift straight away to the tab overview. Nothing is left floating over the
   switcher.
6. Open a private tab (long-press the tabs button). Close it from the overview.
7. Switch workspaces with the bottom switcher. The Zen folders and essentials of each workspace show.
8. Open Settings and close it. Open Share on a page and close it.

## Page and bar

- `sim` The address bar shows the committed host. While a cross-origin page loads, it keeps the old one.
- `sim` Upright iPhone, Search Sheet style: + and the address open the search panel with the keyboard, the page
  stepping back, dimmed. Tapping the page, Cancel, Return or a pull down on the field closes it; a pull let go short
  springs back with the keyboard up. The panel keeps its height when its list is pulled up. A pull down from the
  list's top closes it, the page following; from a scrolled list it scrolls back first. A hardware keyboard (simulator typing) still shows the panel.
- `sim` **(was broken)** Open Search at Launch on, last tab on a page: a cold launch shows the page, then search rises
  with the keyboard and the page steps back. It used to stand on black. Same with the sheet on iPad. On Cancel the
  picture fades into the reloaded page.
- `sim` Same with Lock Fir on: after unlocking, the page is behind search, not a picture of the lock.
- `phone` Same launch: search and keyboard rise together, with no freeze and jump part of the way.
- `sim` **(was broken)** Intelligence Search started from the panel over the deck opens its sheet.
- `sim` Turn the phone with the panel up: search moves into the sheet. On the side and on iPad the search sheet grows
  out of the address capsule; with Reduce Motion it slides up as a plain sheet.
- `sim` **(was broken)** Dark mode on a light page: the search sheet and the page menu grow out of the bar's glass and
  melt back into it. Closing used to shrink into the bar as a black capsule.
- `sim` With New Tab set to Start Page, tapping the address puts the field in the bar's place with no sheet; it rides
  up on the keyboard. Cancel, or putting the keyboard away, brings the bar back. Landscape still uses the sheet.
- `sim` **(was broken)** A page printing `100svh` and `100lvh` shows less than the screen height, as in Safari. They were
  the whole screen, and a site menu that tall ran under the bar out of reach. `100vh` stays the full height.
- `sim` Settings > Tabs > Tabs Button > New Tab: in portrait the tab count becomes +, a tap opens a new tab, and touch
  and hold shows the menu with Show All Tabs on top. Landscape and the Duo's column keep the tab count beside their +.
- `sim` **(was broken)** Start Page mode: Cancel or Return takes the keyboard down with the field riding on it, then the
  field fades into the bar. Removed at once, both vanished in one frame.
- `sim` **(was broken)** Start Page mode on a page, Cancel: the start page or results stay put while they fade (they
  dropped by the status bar's height and slid back). On the way down the magnifier turns into the menu icon and the
  address into the host where the bar has it; the bar's buttons fade in after. Dark and light.
- `sim` **(was broken)** Same, on a page with back history: the field's left edge slides to the address capsule's,
  and back, reader, share and reload fade in after the landing (they popped in at once). Debug > Slow Animations
  shows the fade.
- `sim` **(was broken)** Cancel, then tap the field as it rides down: the search still closes (the keyboard came back
  with the field's text faded out). Tap the address while "Reader Available" shows, then Cancel: the bar shows the host.
- `sim` Start Page mode on a blank tab: while the field is up, the tab's own start page shows behind it and its tiles
  open in the tab.
- `sim` **(was broken)** Start Page mode on a blank tab: Go on a typed address, or a tile behind the field, takes the
  keyboard down with the field riding on it. A fast page used to cut the field off in one frame.
- `sim` Start Page mode: turning the phone with the field in the bar moves the search into the sheet, never both at once.
- `phone` Start Page mode: the keyboard comes up as fast as in Safari (FrameMeter stall well under the sheet's).
- `sim` **(was broken)** Start Page mode, + on a page (corner button set to New Tab, or the page menu): the new start
  page slides in from the right as a swipe past the last tab does, also from a tab that isn't last. It used to cut.
  Its bar grows from the compact capsule as it lands (it jumped wide at the end), and with text on the clipboard
  the paste button never shows a blank grey square or a bare icon for a frame.
- `sim` **(was broken)** Start Page mode, swipe the bar past the last tab and let go: the new tab's bar grows to full
  width as it lands, as with +. It stayed short, then jumped wide. Called off, no tab is added.
- `sim` Page menu grows out of the menu button or the address. With Reduce Motion it slides up.
- `sim` **(was broken)** Page menu with a large text size (Larger Text on, a middle step): a swipe up from half height
  always raises the sheet with its list at the start; only at full height does the list scroll. Drag it down by the
  address and the list is at its start again. It used to scroll or rise by chance. (UI test)
- `sim` **(was broken)** Page menu at half height: drag it down slowly and back up, it follows the finger and stays open;
  let go lower and it slides away. It used to close at the first move. (UI test)
- `sim` **(was broken)** Page menu raised to the top: dragged down, its bottom corners stay round. They were cut square.
  The same for Settings.
- `sim` **(was broken)** Tap the page menu shut and swipe the bar sideways at once: the address moves with both ends
  whole and never blinks. After a drag shut it is there as soon as the menu uncovers it.
- `sim` Settings with a page open in it: the swipe from the left edge goes back one page, it does not close Settings.
- `sim` Page menu on iPad and on an iPhone on its side: the list scrolls to its last row.
- `sim` Page menu raised on the Duo with a large text size, then the Duo opened or closed: the list still scrolls to its
  last row on the other screen.
- `sim` **(was broken)** Rows go under every header the same way, blurred with a thin line, as in iOS Settings: the page
  menu at full height, its Extensions page, Settings, the search sheet, and the search panel above its field. Check
  light and dark. The page menu's rows used to show through the address.
- `sim` iPhone Duo outer screen, Full-Width Pages on: en.m.wikipedia.org's search and account buttons sit left of the
  camera pill and open; the header's background and the article stay full width. m.youtube.com's Sign in shows as its
  icon left of the pill; ebay.com's camera and search buttons sit left of it. Same on the open inner screen, where
  the pill is shorter: ebay.com's search field stays full width there. With Full-Width Pages off, or on an iPhone,
  pages are untouched.
- `sim` **(was broken)** Close the page menu and lift to the tab overview at once. The address capsule must not stay
  over the switcher.
- `sim` **(was broken)** With an add-on installed, the bar's buttons don't overlap the address text.
- `sim` **(was broken)** Tap a field at the bottom of a page as tall as the screen (a chat page, Google's AI Mode): it
  comes up above the keyboard, and closing the keyboard puts the page back. It stayed under the keys. Same upright on
  iPad. A field in a fixed footer stays above the keyboard while the page scrolls. (UI test)
- `sim` **(was broken)** Find on Page, a word in the page's last line: the match shows above the find bar, upright and on
  the side.
- `sim` **(was broken)** Find on Page, then the search key: only the find bar is at the bottom, with nothing of Fir's bar
  under it. Closing find, a link that opens a new tab, or a link from another app brings Fir's bar back. (UI test: the bar coming back)
- `sim` The bar collapses on scroll and expands on tap or when a new page starts loading.
- `phone` **(was broken)** Scroll to the very end of a long page and hold: the bar stays as it is and the page stays
  still (the bar flipped between pill and full and the page shook; the simulator never showed it).
- `phone` Scrolling a long page stays smooth (FrameMeter: about 115 fps at 120 Hz).
- `sim` **(was broken)** A page on a host too long for the bar shows the end of its host in the bar, in the page menu and
  over the search, with the start cut.
- `sim` **(was broken)** In the search panel, Edit, Show All and Sign In open over the search; closing them brings the
  search back with its keyboard.
- `sim` **(was broken)** Type the first letters of a visited site, delete one or add a space, and tap Go: Fir searches
  for the text instead of opening the site.
- `auto` **(was broken)** `localhost:8080` opens; `3.14` and `hello...` are searched. Searching `c++` keeps the plus
  signs.
- `sim` **(was broken)** Start Page mode, a blank tab in front: clearing all history empties both rows at once.

## Swipes and lift

- `sim` Swipe the bar sideways to move to the next and previous tab. Past the last tab a new tab slides in.
- `sim` Call off a swipe halfway: the page returns and the tab doesn't change.
- `sim` Lift the page with the bar into the tab overview. Fling it back down to call it off.
- `sim` Lift slowly: the address capsule splits into round drops that become Settings, More and the workspace switcher,
  and symbols swap about half-way, never two on top of each other. Drag back: it merges and looks as it did at rest.
  With and without a back button, with a collapsed bar, light, dark and Private.
- `sim` Swipe the bar to another tab and wait two seconds: the corners of the page are square and the page
  menu opens.
- `sim` Swipe the bar to another tab and lift at once: the tab that slid in goes up, not the one that left.
- `sim` Right after letting go into the overview, tap Settings, More or +, or swipe the switcher: the overview takes it.
- `phone` The same lift at full frame rate, and no button stays pressed in size.
- `phone` **(was broken)** Lift slowly on a heavy page such as x.com and keep the finger moving: the page follows
  evenly. In a recording every other frame repeated until the finger let go.
- `phone` **(was broken)** Type in the search panel: rows and their lines end as far from the right edge as from the left.
  On iOS 27.4 they ran to the edge; the simulator on 27.0 never showed it.
- `sim` A second swipe during the first one's landing still counts.
- `sim` Edge swipe goes back and forward in history, using WebKit's own gesture.
- `sim` Pull a page down from its top: a row of three actions shows above it, Reload picked. Let go straight down to reload; pull,
  move left and let go for a new tab (sheet or start page, as in Settings > Tabs); move right for Close Tab, and
  the neighbour shows. The pick ticks on each change (`phone` for the haptic).
- `sim` Pull, then push the page back up before letting go: nothing happens. A flick from the middle up into the
  top bounce shows no row.
- `sim` On a private page, pull left: the new tab is private. On a Zen folder tab the right action is moon.zzz,
  and letting go there unloads the tab, which stays in its folder.
- `sim` A pull that starts a few points from the left edge and moves right still closes the tab, with no back swipe.
- `sim` With Settings > Tabs > Pull-Down Actions off, an already open tab shows the system spinner on a pull and
  reloads; turned back on, the same tab shows the row.
- `sim` **(was broken)** On dtf.ru, whose header is fixed, the header moves down with the page and the row sits in the
  strip above it, never over the header (it used to cover the header).
- `sim` **(was broken)** Pull left for a new tab: the page returns and the row leaves before the new tab or sheet shows
  (it stayed under the search sheet). Letting go pops the picked button; a straight pull turns the arrow once and the
  page returns within half a second (it used to hold until the load ended).
- `sim` **(was broken)** Pull right to close: the neighbour shows at once and the closed page flies up and fades, as a
  card swiped up in the overview. The deck never shows under it (it did when the live page flew).
- `sim` The capsule is clear glass, untinted: visible on a light strip (dtf.ru) and on a dark page, where the symbols turn light.
- `sim` Short of the threshold the pick is only a bolder symbol; past it a glass capsule grows in under it, with no colour
  (`phone`: one firm tap). Pushing back above the threshold takes the capsule away.
- `sim` Pull right on a private page: the live page flies up, not a picture of it, so the private cover holds until
  the tab is gone.
- `phone` Pinching at the top of a page zooms it and never shows the row.
- `phone` Thresholds and the feel of the pick are judged on the phone.
- `phone` **(was broken)** Right after the bar settles collapsed, flick a page with a fixed header (dtf.ru) to the
  top: the bar expands while the page moves, and the header stays through the bounce.
- `sim` **(was broken)** A tab left for over a minute stops counting as visible: a page writing
  `document.visibilityState` into its title shows `hidden` meanwhile, and swiping back shows it without a reload
  or white flash. Hidden tabs used to run as visible, and each one slowed every return to the app by 30-45 ms.
- `sim` Audio playing in a tab left for over a minute keeps playing.
- `sim` **(was broken)** With an essential's tab open, pick that essential in the search sheet over another page:
  the tab grows out of the tile over the sheet, the keyboard going down, and the sheet is gone underneath.
  A second tap during the grow does nothing. It used to swap in at once. From a blank start
  page (Start Page mode) it grows out of the tile and the blank tab closes. An open local pin slides in instead.
- `sim` **(was broken)** Swipe the bar to a neighbour and, before it lands, open a link from another app: that link's
  tab stays in front.
- `phone` **(was broken)** Drag a deck card up a little, then let a call or Notification Center take the touch: the card
  goes back in place, and the next swipe acts on the card under the finger.

## Tab overview: Cards

- `phone` Swipe a card up slowly: small ticks along the way, a double pulse past the closing point and then quiet,
  no jump of the card. Back below it the ticks return, and letting go there keeps the tab.
- `sim` Swipe the deck sideways. Swipe a card up to close it. Pull a card down to open it. Both work on a
  neighbour showing at the side too: that card goes or opens, and the front card stays in front.
- `phone` **(was broken)** Swipe back and forth through the deck: it stays smooth. FrameMeter shows at most a
  late frame or two with nothing loading; the bars, pins and card menus were rebuilt on every step.
- `sim` Tap a card: the page grows out of it. Close the page: it shrinks back onto the same card.
- `sim` A Zen folder shows as a stack. Tap it to fan it out. Its title menu collapses it again.
- `sim` **(was broken)** Touch and hold the front card, close the menu, then at once tap the card, swipe the deck, or
  pick Pin, a folder or Close Tab: no copy of the card hangs over the page or the deck. While it lifts and lands the card
  is one opaque picture: no second copy at its old place, nothing shows through, no dimmed frame. Same in Grid.
  Holding a side card opens no menu (it does with VoiceOver).
- `sim` **(was broken)** Open "..." in the overview, close it, then at once tap a card, or tap Private in the switcher:
  "..." shrinks away with the overview and never stays over the page or the switcher. Same on a page: hold the tabs
  button, close its menu, tap the button at once: its count does not stay over +.
- `sim` A long press on the front card lifts its picture alone and opens its menu: a row of Pin, Save and Share, then
  essentials, folder actions and close. The title has no chevron. Swipes, close-up and pull-down still drag.
- `sim` Copy Link, Pin, bookmark and essentials, from the page menu, card and grid menus, tiles and the link sheet,
  show one capsule under the island above any sheet, with a haptic. Never over the app lock.
- `sim` **(was broken)** Tap another workspace in the switcher (or swipe to Private) and press + at once: the new tab
  opens in that workspace, not the one being left. Same in Grid.
- `sim` Essentials and pinned tiles are pale until opened. Tap one: a tab opens and the tile goes full. Switch away,
  tap it again: the same tab comes back, even after it moved within its site, and no new tab is added. Close that tab:
  the tile is pale again. A relaunch keeps the tie. In a private tab's start page an essential opens privately.
- `sim` **(was broken)** In a tab opened from an essential or a pin, tap a link to another site, a link that redirects
  to one, and type another site's address: each opens a new tab, and the tile still leads back to its own site.
  A link within the site stays in the tab; in an ordinary tab all of them stay. Local test: pin a page on
  `127.0.0.1`, link to `localhost`. The tied tab used to follow, and the tile then led to the other site.
- `sim` **(was broken)** Open Duo screen, grid overview with a folder above the selected card: opening a card
  grows only that card; a card from the folder above used to rise and slide across the page. A pale essential's
  new tab grows out of its tile, not out of the corner; in Cards no deck card slides over it. Lifted mid-grow,
  it lands on its new card, not back in the tile.
- `sim` **(was broken)** Duo outer screen, a pale essential for a site with a dark page: the screen never flashes white
  while the page grows. The icon sits mid-page on the theme's background, stays at least half a second from the tap and
  fades into the page, never cut. Offline, the error page shows at once, not after the icon.
- `sim` A "..." button sits right of Settings at the left of the bottom bar (between Settings and + in the Duo's
  column). Its menu has Unload Other Tabs, Close All, then the folders in deck order. Pick a folder: the deck fans it out and centres its first card, also
  when another folder was open. No button on a device page, in locked or empty Private.
  Switching to one of those, the button fades and scales out at once, never pops. Right after a switch, the menu acts
  on the workspace on screen.
- `sim` The overview has no top buttons and no workspace title, upright or on its side: the essentials row is at the
  top, and Settings, "...", the switcher and + share the bottom bar. Switching between a Zen workspace with tabs
  and one without (its page of pins), the essentials stay at the same height.
- `sim` Behind the deck, the front card's page shows blurred and dimmed; swiping to a card of another colour
  crossfades it without a jump or a moment of lighter background, light and dark. Grid, a device page and locked
  Private show the plain material.
- `sim` **(was broken)** In dark, swipe from a light page's card to a blank new tab's and back, slowly, then back and
  forth in one drag: the background changes evenly. It turned grey or dark in one frame.
- `sim` Drag the switcher slowly from a tinted Zen workspace to Private, in light and dark: the tint fades and the
  background darkens with the finger, no vertical edge. A long workspace name ends in an ellipsis inside the capsule.
- `sim` iPhone on its side and the open Duo: a Zen workspace's essentials and pinned tabs stand in a column on the
  left, inside the safe area (clear of the island either way round); the cards' tucked stack stays right of it, and
  folder headings keep their icon, count and chevron. A workspace without tabs lists its pinned tabs and folders
  beside the column. iPhone upright and the closed Duo keep the row above the cards.
- `sim` A workspace with both essentials and pinned tabs: a star/pin switch, as tall as the tiles, starts the row
  (stacked at the top of the column on a wide screen) and shows one kind at a time. The choice is kept per
  workspace across relaunches; it scrolls away with the tiles and comes back at the row's start. With only one
  kind there is no switch.
- `sim` **(was broken)** iPhone on its side, switch to a workspace with tabs: once the slide stops the cards stay put.
  They jumped ~30 pt sideways for a few frames (phone: stayed shifted) as the deck went live. Also switch to the
  local tabs page ("N Tabs", no pins column): it kept the jump after the workspaces were fixed.
- `sim` **(was broken)** iPhone on its side, switch workspaces: when the slide stops, the tint fills both sides
  at once and the page doesn't jump. A side stayed untinted for ~150 ms and the page jumped ~36 pt.
- `sim` After a cold launch, a tab not opened yet loads when its card is tapped or it is swiped to, with its bar buttons.
  Restored tabs get their web view only then; closing one that never loaded works and Undo brings it back.
- `sim` **(was broken)** Close a blank tab and tap Undo with Recently Closed empty: the tab comes back. It crashed.
- `sim` **(was broken)** With one tab, close it from the tab overview (cards and grid): Fir goes on into the new tab
  left in its place, as Safari does; Undo brings the closed tab back. It used to stay in the overview.
- `phone` **(was broken)** Signed in, close every tab of one Zen workspace from the overview: a new tab opens in that
  workspace; Undo brings the closed tab back and drops the blank one. It used to jump to another workspace's tab.
- `sim` **(was broken)** Signed in, with a Zen folder in the workspace: quit Fir, open it, and tap the tabs button at once.
  The page shrinks straight onto its card. The sync's new layout used to send it one card aside first.
- `sim` **(was broken)** Swipe one card up and at once pull the next one: it starts under the finger, with no jump.
- `sim` **(was broken)** Pull a card down to open it and go straight back to the overview: the card is in its place.
- `sim` **(was broken)** Wide deck: close a card to the left of the front one: the front card stays in front.

## Tab overview: Grid

- `sim` The page grows out of its cell and shrinks back into it, landing exactly on the cell.
- `sim` Pick a folder from the folder button by Settings: it opens and the grid scrolls its name to the top.
- `sim` **(was crossfading)** Open a closed folder in the grid: its cards slide out of the pile into their places and
  the cells after it move to make room; closing slides them back into the pile. No row fades. Try a folder whose
  cards land in a lower row (third pile in the first row on the open Duo): they used to fade in place.
- `sim` **(was broken)** Scroll so the current cell is off centre, then open it: the grid stays still while the page
  grows. It used to jump to centre the cell at the tap.
- `sim` **(was broken)** After closing a page, its cell shows its picture and the selected outline. A LazyVGrid kept
  the picture hidden.
- `phone` **(was broken)** In the grid, scrolled to the end, close the selected tab and the last one in its row: the
  grid rises in one smooth motion. It jumped a third of a row, paused, then slid, as it centred the next selected
  cell and showed its page behind the grid.
- `phone` **(was broken)** With more tabs than fit, swipe the bar to another workspace and back: the grid slides in
  already on the selected cell and stays put as the switch settles. It came in at the top, then jumped to the cell.
- `sim` **(was broken)** Drag the switcher slowly to another workspace and back, open a tab, close it: the page grows
  out of its cell and lands on it. It came from off screen, where the cell had slid. Needs a grid that doesn't scroll.
- `sim` Swipe a cell left past a third of its width: it slides off and closes. A shorter swipe returns it.
- `sim` A flick back to the right keeps the tab, however far the cell went.
- `sim` A cell dragged right follows with growing resistance and springs back; it never closes that way.
- `sim` The close button sends the cell off to the left like a swipe, then the cells after it slide into place, from
  one row up to the previous one. A quick second tap closes nothing more.
- `sim` **(was broken)** Close a cell and tap Undo while it is still leaving, by button and by swipe: it comes back in its
  own place and its close button works. It used to come back off screen with a dead button.
- `sim` **(was broken)** A cell sliding back stays above its left neighbour the whole way.
- `sim` **(was broken)** A swiped cell's title fades out and doesn't run into the neighbour's title.
- `sim` **(was broken)** Titles scrolled under the bottom bar fade out instead of showing through the glass.
- `sim` A closed folder is one cell with a pile behind it. Tap it to open; the folder name's menu collapses it.
- `sim` A Zen folder tab shows the unload button (moon) only once it has been opened. Unloading keeps the cell.
- `sim` With the grid open, turn on Reduce Motion, come back and close a cell by its button: it goes at once, no fly-off.
- `sim` Grid scrolls vertically while a horizontal swipe is not in progress.
- `sim` **(was broken)** Touch and hold a cell: the menu lifts the card alone in its rounded shape, nothing cut and no
  grey box around the title. The cell's own 4% press growth and a menu over card and title both clipped the lift.

## Tab overview: order

- `sim` Settings > Tabs > Order Tabs By, Recently Used: open A, B, C in order, then go back to A; the overview shows
  B, C, A in both Cards and Grid, the tab in use last. Swiping the bar still goes A, B, C.
- `sim` **(was broken)** With Recently Used, tap the last card or cell: the others stay still while the page grows. The
  grid used to reshuffle under the growing page. Back in the overview, that tab is last.
- `sim` **(was broken)** Relaunch with Recently Used in Cards: the deck opens on the selected card, not another slot.
- `sim` With Recently Used, close the selected (last) card in the overview: the card before it is selected, not a
  neighbour in opened order.
- `sim` Switch Order Tabs By from the overview's Settings: the deck still shows the selected card in front.

## Workspaces and sync

- `sim` Sign in with the Mozilla account. Zen workspaces, essentials, pinned tabs and folders appear.
- `sim` A change made in Zen on the computer (a new folder tab, a new pin) appears after sync.
- `sim` Adding a tab to a Zen folder or removing it from Fir shows up in Zen.
- `sim` Send a tab to a computer: it arrives there.
- `sim` A new-tab search opens in the workspace it was started from, even after the keyboard hides.
- `sim` Sign out: local passwords, history and bookmarks are wiped before sync disconnects; Zen keeps its bookmarks.
- `sim` Bookmarks from Zen appear under Toolbar, Menu and Other in the start page's Bookmarks > Show All after sync;
  one added in Fir shows in Zen's Mobile Bookmarks. A bookmark opened from Show All loads where the start page would.
- `sim` The page menu's bookmark icon fills on tap and empties on a second tap; the card menu offers Add/Remove
  Bookmark. The start page grid shows the newest ten Mobile bookmarks.
- `sim` Edit at the end of the start page and of the search sheet switches Bookmarks, Frequently Visited and Recently
  Visited; with all three off Edit still shows. Settings > Tabs has the same switches and they stay in step.
- `sim` Typing a bookmarked page's name in the search sheet lists it with Bookmarks beside its host; not with a
  keyword chip.
- `sim` Visit three pages in one tab, open another tab and pick Unload Other Tabs in the tabs-button menu. The deck
  keeps every card's picture and title; the item is gone from the menu until another tab loads a page. Open the
  unloaded tab: its page loads again and Back leads to the two pages before. In Private the item never shows.
- `auto` **(was broken)** Visit two pages in a tab, open another tab, quit Fir and open it twice: the first tab comes
  back on its second page and Back opens the first. Its page is today's, not yesterday's copy.
- `sim` Clear All History, quit Fir and open it: the tabs keep their pages and have no Back. The same after deleting
  a page in History that is under a tab's Back, after turning Remember History off, and after signing out.
- `sim` Quit Fir, turn the network off, open it on a tab with Back and Forward: Can't Open This Page. Turn it on and
  tap Try Again: the page loads, Back and Forward lead where they did.
- `phone` Leave a tab with a few searches overnight: Back goes through them the next day.
- `phone` Unload Other Tabs with ten or more opened tabs in a workspace: Xcode's memory gauge drops.
- `sim` After Unload Other Tabs, and after a relaunch, every card but the one in front shows a moon after its title,
  in the deck and in the grid. Opening a card takes its moon away; a blank new tab never has one.
- `sim` In a test Zen workspace with a folder, open a folder tab and one more tab, then pick Close All 2 Tabs in the
  tabs-button menu. The page shrinks onto its card, then the cards leave: no blank tab, the folder tab is back to an
  unopened card, the deck stays on that workspace and its title has no chevron. Unopened folder tabs are not counted.
- `sim` Open tabs again, then touch and hold + in the overview: Close All clears it the same way.
  A workspace without folders shows its pinned list afterwards, and an essential opened there is pale again.
- `sim` Close All among this iPhone's own tabs and in Private still leaves one blank tab.
- `sim` With a pinned tab and a local folder among this iPhone's tabs, pick a test workspace in Settings > Workspaces >
  Default Workspace. **(was broken)** The question grows out of the row once the menu has closed (it popped in at
  full size). Cancel keeps None; Move Tabs turns them into loose cards there. The switcher shows Private, that
  workspace, then the rest, with no "N Tabs" item.
- `sim` With a default set and a private tab in front, run `xcrun simctl openurl booted
  'firbrowser://open?url=https%3A%2F%2Fexample.org'`: the page opens as a regular tab of the default workspace. The
  same with another workspace's tab in front.
- `sim` Pick None again: the "N Tabs" item is back with the earlier pins on its start page, and the moved tabs stay
  in the workspace.
- `phone` Settings > Sync > Device Name: a new name shows in Zen's Send Tab to Device within a minute; an emptied
  field comes back with the current name; offline, the old name returns on reopening Sync.

- `phone` **(was broken)** Swipe the switcher to another device's tabs and tap a tab at once, before the switcher
  settles; close the page: it shrinks onto its card in its workspace. It used to fade out over the device's list.
- `phone` **(was broken)** In a Zen workspace, offline: Pin, Unpin and Add to Essentials each say they failed and the
  card's mark goes back. Pin and at once Unpin leaves nothing in Zen.
- `phone` **(was broken)** Offline, move a folder of this iPhone's tabs to a workspace: it comes back whole, pins too.
- `phone` **(was broken)** Close a Zen folder card from its menu, then Undo: the tab is in the folder again, in Zen too.
  After following a link in it first, the folder in Zen still holds the old address.
- `sim` In a new tab whose page is readable but still loading, start a bar swipe and call it off: the page stays, no icon over it.
- `phone` **(was broken)** Unpin an essential or a pin in Zen: after a sync its open tab here loses the mark.
- `phone` **(was broken)** Three tabs sent from Zen at once open as three tabs, the last one in front.
- `phone` **(was broken)** Sign out during a sync and close Fir at once: at the next launch Passwords, History and
  Bookmarks are empty.
- `phone` **(was broken)** Remove this iPhone in the Mozilla account: Settings > Sync offers Sign In Again and keeps the
  data. After signing in, a password saved meanwhile reaches Zen.
- `phone` **(was broken)** Change the email of the Mozilla account, then sign in again: nothing on the iPhone is removed.
- `phone` Delete Fir and install it: signed out. Install a new build over a signed-in one: still signed in.

## Private and locks

- `phone` Private tabs lock with Face ID when the app goes to the background. The lock covers sheets.
- `sim` Nothing from a private tab shows in history, Spotlight, Handoff, snapshots or Live Activities. A private
  tab offers no bookmark action, in the page menu or the card menu.
- `sim` Privacy & Security > Remember History off: new pages don't appear in Settings > History; older entries stay.
  History > Clear offers Last 15 Minutes, 30 Minutes, Last Hour, Today and All History; each removes only that span.
- `sim` Closing the last private tab clears its data. The Private section shows its empty page.
- `sim` **(was broken)** With a regular tab selected, the overview on Private covers the app switcher with Private
  Browsing, as a private tab does. It used to show the private cards.
- `sim` **(was broken)** With a private tab in front, leave Fir: nothing of the page or its address can be read
  through the cover in the app switcher, in light and dark.
- `sim` **(was broken)** Leave Fir with a private search open and come back, Lock Private Tabs off: the search is still
  there with its text and the keyboard. With the lock on, it is gone.
- `phone` The app lock, when on, shows over everything on launch and on return.
- `phone` Turning a lock off asks for Face ID.
- `sim` Leaving with a private tab or the Private overview shows the cover in the app switcher at once; coming back
  fades it out. Leaving again mid-fade covers at once.
- `auto` **(was broken)** Lock Private Tabs on: from a private tab, pick a regular tab, open a new one, tap a pin, swipe
  to a regular tab, or open a link from another app. Each time Private is locked afterwards.
- `phone` **(was broken)** With Always Use Reader for a site open in a private tab, leave and come back: the lock shows,
  with no Reader over it.
- `phone` **(was broken)** A private page's alert, full-screen video or picture in picture is gone when Private locks.
- `phone` **(was broken)** Close a private tab, leave Fir, come back: Undo no longer offers it.
- `phone` With VoiceOver, nothing behind Lock Fir or the private lock is read.

## Links in and out

- `sim` **(was broken)** "Continue with Google" (a page's window opened empty, then sent to Google) shows Google's page
  in a new tab. It used to bring up the search sheet, and sign-in waited until that was closed.
- `sim` **(was confusing)** A source in Google's AI overview opens in a new tab whose bar shows a spinner and
  "Loading…" until the page commits, then its address. It used to look like an empty new tab.
- `sim` **(was broken)** Offline, Try Again keeps the error page up while it retries. It used to flash a blank page on
  every tap. Back online, Try Again loads the page.
- `phone` With Fir as the default browser and Open Links in a Sheet on, a link from another app opens in the link
  sheet over the page, closing any other sheet (search included). The arrow, or pulling the sheet to the top, makes it
  the tab in front at the same scroll position; swiping down drops it, and the page is in history.
- `phone` A second link while the link sheet is up takes its place and keeps the workspace picked for the first.
- `phone` With a private tab in front, a link from another app opens in a regular sheet, never private.
- `phone` With Lock Fir on, leaving Fir with the link sheet up and coming back shows the lock over the sheet.
- `phone` With Open Links in a Sheet off, a link from another app opens in a new tab in front of any open sheet.
- `sim` A link to another app (for example `maps://`) asks with Open Once, Always Open, Never Open and Cancel. Always
  Open: the next one opens at once on any site; it isn't kept if no app opened. Never Open: a tapped link shows "App
  Link Blocked", a script's link nothing. An App Store link offers no Always Open.
- `sim` **(was broken)** A tapped `https` link to a site with an installed app (`maps.apple.com`) opens the app the first
  time and asks from the second on, with Open Once, Always Open, Never Open and Open in Fir, also from a new window. It
  used to open the app every time. (UI test: a web link asks before its app)
- `sim` In a private tab such a link asks with Open Once and Open in Fir if Fir has opened the site's app before, and
  loads in Fir if not. (UI test: a private web link opens no app unasked)
- `sim` From a pinned tab such a link asks as well; Open in Fir opens it in a tab beside, however long the answer took. (UI
  test: a pinned tab keeps its page after the question)
- `phone` A short link (`bit.ly`) reaches the app of the site it leads to, as answered for that site. A link to
  a site with no app here never asks and opens as fast as before.
- `sim` Clearing History, or turning Remember History off, makes the next such link open its app at once again; saved
  answers stay.
- `phone` Tapped `tel` and `facetime` links don't ask: iOS confirms the call itself.
- `phone` **(was broken)** A tapped `mailto` or `sms` link asks before opening Mail or Messages until an answer is
  saved. It used to open them at once.
- `sim` With Always Open saved for `maps`: a page opening it on a timer, reloading itself, or opening several windows
  from one tap gets Maps once, then one question at a time. A page that came from another app asks first. A link in an
  iframe opens nothing. A private tab asks with Cancel and Open.
- `sim` Settings > Privacy & Security > Opening Other Apps: websites and link types are listed apart; changing or
  deleting an answer counts for the next link without a reload; the edge swipe goes back one page.
- `sim` A Violentmonkey script that sets `location.href` to an app's link follows the saved answer. With `GM_openInTab`
  it does too, but leaves an empty tab behind, and the next one asks until the page is tapped.
- `phone` With Lock Fir on and Always Open saved, a page on a timer opens nothing while the lock is up.
- `phone` Share on a page offers Add to Home Screen. Private tabs share only the URL.
- `sim` Long-press a link: the glance opens at once with no menu, and a plain tap still follows the link. A long
  press inside a glance opens a glance over it. A regular long press is in history even if swiped away.
- `sim` The glance's "..." menu: Open in New Tab adds a tab behind and keeps the sheet; Open in Private Tab, Copy Link,
  Share work; without Zen, Open in This Tab loads the page in the tab it came from and adds no tab.
- `sim` Long-press a linked picture (a Wikipedia infobox image): "..." offers Save Image, iOS asks once for add-only
  access, and the picture lands in Photos. A text link has no Save Image.
- `sim` iPad: hold a link and drag it away: no sheet opens. Hold and lift without moving: the glance opens.
- `phone` iPhone: hold a link still: the sheet peeks up, then the same sheet rises smoothly into the glance (no jump,
  the dimming grows with it), no second sheet over it. Lift early, also while the sheet peeks, or start scrolling: the peeking sheet slides down and the link stays unopened.
  A hold a bit shorter than Safari's preview (about 0.4 s) opens the link as a plain tap, with no sheet. Hold plain text or a video: no peek. The sheet never springs up without a peek first.
- `phone` Pull a glance to the top: it becomes the tab as soon as it settles, with no pause on the full sheet. Tap its
  arrow: the header folds away, the live page fills the screen and becomes the tab with no black or blurred frame.
- `sim` A slow page in a glance: glass and a spinner, never a white page, then the page fades in. A page with a dark
  top bar (rfc-editor.org): the header takes its colour with light controls, no line between; scrolled past it and
  at rest, the header follows the new top. The page runs to the screen's foot with no fade.
- `phone` With Dark Reader on and switched off for a site, a glance of that site shows its own light colours, the same
  as after opening it as a tab.
- `sim` Signed in to Zen, a glance shows the workspace button; Open in > This Tab then the arrow loads the page in the
  tab it came from.
- `phone` A glance in a private tab has no workspace button, and the arrow opens a private tab.
- `phone` Signed in to Zen, the link sheet's workspace button shows the workspace's emoji (or first letter); picking
  another workspace and tapping the arrow puts the tab there.
- `sim` Spotlight text and Shortcuts input are always searched, never opened as an address.
- `sim` Home Screen quick actions: New Tab follows the New Tab style like its control; New Private Tab opens private search.
- `sim` Control Center lists Search, New Tab and New Private Tab. Search opens the search sheet in both New Tab
  styles; New Tab opens the start page in Start Page style and the search sheet in Search Sheet style.
- `phone` The same controls on the Lock Screen, with a control placed before an update still working.
- `sim` The small and medium widgets have Search, New Private Tab and Voice Search. Each opens its own search from a
  closed Fir and from one in the background, and a tap beside the buttons opens search. The Lock Screen circle searches.
- `sim` **(was broken)** New Private Tab on the widget, from a closed Fir and from one in the background, with Lock
  Private Tabs on and off: the private search opens with the keyboard, and the Private Browsing cover never flashes.
- `sim` The widget in light, dark and tinted looks, and in German: the word Search fits, the symbols stand out.
- `phone` Voice Search on the widget: the words appear in the field while you speak, and a pause opens the search. Try
  English and Russian keyboards, and switching the keyboard before the first word.
- `phone` While it listens: typing, Stop, Cancel and saying nothing each end it, open nothing, and the orange
  microphone dot goes out. Music that was playing goes on.
- `sim` Voice Search tapped with What's New still up, then Home and back: closing What's New starts no listening.
- `sim` Voice Search with a link sheet left open: the sheet goes and the listening field shows, never under it.
- `sim` Voice Search with the microphone refused: an alert offers Settings, or typing in the search sheet. On an iPad
  with the search sheet left open too.
- `sim` Voice Search with nothing said, then a search keyword typed (`wiki fir`): its chip appears.
- `phone` **(security)** Voice Search with Lock Fir on: Fir listens only after the unlock. Leaving Fir while it listens
  puts the microphone out, and coming back does not start it again.
- `sim` Share sheet in Safari: Fir shows the page title and host. Open in Fir opens the link in a new tab in front.
- `sim` Share sheet signed out: Send to Device asks to sign in to Fir. Signed in: the account's devices are listed.
- `phone` Send to Device from the share sheet: the tab opens on the chosen device and the sheet closes with a tick.
- `phone` A link shared as text from a messenger (Telegram) is found, and Open in Fir opens it.
- `sim` **(security)** Fir's own share sheet on a private tab: Fir's row shows No Link, so the address stays private.
- `sim` **(security)** A page linking to `firbrowser://open?url=...` does nothing: no dialog, no new tab.
- `sim` **(was broken)** A link that opens a download in a new window leaves no blank tab behind.
- `sim` **(was broken)** On a page in the link sheet, a link that opens an empty window keeps the page.
- `sim` **(was broken)** Share from a private link sheet: Fir's own row gets no link, as from a private tab.
- `sim` **(was broken)** Save Image on a large picture (over 10 MB) works.

## Passwords

- `sim` On an https sign-in page, a saved login is offered and fills. Nothing is offered on http.
- `sim` After signing in with new details, Fir offers to save them.
- `phone` The Passwords settings page asks for Face ID.
- `sim` With Save and Fill Passwords off (Settings > Passwords, shown without unlocking), Fir neither offers a
  saved login nor asks to save one; the keyboard's own Passwords button still works.
- `phone` **(was broken)** A sign-in page opened in the link sheet offers the saved login and asks to save a new one.
  Signing in with the keyboard's Go asks too.
- `sim` **(was broken)** A form with the current password and the new one twice offers to update the saved login to the
  new one.

## Content blocking and site settings

- `sim` With Block Ads & Trackers on, a page with ads loads without them. Turning it off for a site reloads that site
  with ads.
- `sim` Filter Lists > Add List with an https list address: it appears under Your Lists with its own title and
  rule count. An http address shows an error; a web page or a list over 150,000 rules shows red text and turns off.
  Swipe to delete removes it. The catalog lists keep working throughout.
- `sim` HTTPS-Only upgrades an http link and warns when the site has no https.
- `sim` **(was broken)** Page Zoom on google.com search results: 70% shrinks the whole page evenly and keeps the
  full width (pageZoom left a blank strip, did nothing or spilled off screen); 130% reflows narrower without sideways
  scroll; it stays after reload and relaunch and on turning the phone; other tabs of the site follow; 100% restores.
- `sim` Page Zoom on a page without a viewport tag (desktop layout) and on one that rewrites its tag after load.
- `phone` **(was broken)** Page Zoom 70% on google.com: no tiny or invisible titles (text-size-adjust shrank em-sized
  text again at every level on a real phone, not on the simulator); scrolling has no jitter or jumps back.
- `auto` **(was broken)** A page's script that types into its own login form and sends it gets no offer to save it.
- `sim` **(was broken)** `https://click.redditmail.com/` opens with the default lists instead of the "blocked" page.
  Pictures from ad hosts on a news site stay blocked.
- `sim` **(was broken)** First launch offline, then online: blocking works from the second page on.
- `sim` **(was broken)** Turn blocking off for a site and tap a link that opens a new tab on another site: ads stay
  blocked there, and reloading either page doesn't change the other.
- `sim` **(was broken)** A site without https, linked over http and tapped twice quickly: one question, or none until
  the https load has failed.

## Reader, translate, downloads

- `sim` Reader opens on an article and closes back to the same scroll position on the page.
- `sim` Translate a page in another language, then restore the original.
- `sim` A download shows its progress and ends up in Downloads, where it can be opened and shared.
- `sim` Long-press an image without a link and tap Save to Photos (a linked image opens the link sheet, see Save Image): iOS asks for access once, the image
  lands in Photos, and Fir stays open.
- `phone` On a site's photo upload (tinypng.com), Take Photo opens the camera and iOS asks for access; Fir stays
  open. The simulator never asks, so only a phone shows this.
- `sim` A page asking for the microphone, or starting speech recognition, in the tab in front gets WebKit's prompt. In a
  glance, a hidden tab or a locked private tab it gets a refusal and no prompt.
- `sim` A site holding the microphone loses it when its tab is switched away, private tabs lock, or Fir goes to the
  background (its track ends).
- `sim` **(was broken)** An https page that redirects to http on a second host, whose https page redirects back to http:
  one question about the second host, no endless loading, and Continue opens it.
- `sim` **(was broken)** Two test sites whose https pages redirect to each other's http address: an error page after a few
  rounds, no endless loading and no question.
- `sim` **(was broken)** A page that sets `location` to another site's http address and at once to a slow page of its own:
  ten seconds later there is still no question about the other site.
- `sim` **(was broken)** An http address whose https page redirects to its www. address, which refuses the connection or
  redirects back to the http one: one question, naming the address opened, and no endless loading.
- `sim` **(was broken)** Translate a page with one very long paragraph: its last sentence is there, translated.

## Add-ons

- `sim` Install uBlock Origin Lite and Dark Reader from addons.mozilla.org. Both work on a page.
- `sim` **(was broken)** An add-on's settings open in a sheet from Settings > Extensions > the add-on > Extension
  Settings, and from the page menu. A link out of that sheet opens in a tab.
- `sim` Disabling and removing an add-on takes effect without restarting.
- `sim` **(was broken)** Install Tampermonkey (`tampermonkey`). Opening a `.user.js` link shows its install page in
  one sheet with the script and Install; Install closes the sheet, and the script runs once on a matching page. Turned
  off for that site, it doesn't run there. Its settings (Extension Settings) open with content.
- `sim` Page menu > Extensions opens a page in the sheet listing every add-on, switched-off ones too. Each opens the
  same page as in Settings, with Open for add-ons that have a settings page. Back and swipe back return; removing
  the last add-on shows No Extensions.
- `sim` Install Obsidian Web Clipper (`web-clipper-obsidian`) and turn on Show in Page Menu on its page. The page menu
  shows it with its own icon above Extensions; a tap closes the menu and opens its popup (after a few seconds when
  the add-on was idle). The row stays after a relaunch, and is gone when the add-on is off or in a private tab.
- `sim` Settings > General > Address Bar Buttons lists enabled add-ons under Extensions. Added, one counts toward the
  three like any button, shows its icon in the bar in the list's order, and a tap opens its popup. Removing the add-on
  drops it from the bar; it never shows in a private tab.
- `sim` With Dark Reader on a light page (info.cern.ch), turning off Allow on info.cern.ch on its page in the sheet
  reloads the page light; another site stays dark, and so does info.cern.ch's state after a relaunch. Settings >
  Extensions > Dark Reader lists the site under Off on These Sites; swiping it to Allow darkens the page again.
- `sim` Dark Reader's popup on a site it's off on shows no address (about:), and its own site button there does nothing.
- `sim` Installing Privacy Badger (`privacy-badger17`) lists "See the addresses of your open tabs" and "See the pages
  you open as they load" under "It will also be able to:"; Cancel installs nothing.
- `sim` **(was broken)** Tampermonkey: popup > Dashboard opens the settings sheet and it stays; deleting a script asks
  and does it.
- `sim` **(was broken)** Install an add-on again: one row, still off for the sites it was off for.

## Onboarding and settings

- `sim` Fresh install (`-onboardingDone NO`): every page shows, the choices on New tabs and Your tabs stick, and Skip
  works from any page. Make it yours sets Tabs Button too; New Tab there shows + in the bar after Start Browsing.
- `sim` **(was broken)** New tabs and Your tabs: a quick tap on either choice animates both sketches both ways (sheet,
  fan, tiles, size, border), and the tick on the choice left goes at once. Search Sheet and Cards used to jump.
- `sim` What's New shows once after an update (`-whatsNewSeen` one below the current list), and never on a fresh
  install.
- `sim` Every settings page opens and closes, and each picker changes the app straight away. New Tab is under Tabs.
- `sim` In a settings subpage, also two levels deep (Search > an engine), a swipe from the left edge goes back one page
  and can be called off; it never closes Settings. On the main page swipe down or Close closes it.
- `sim` Search Settings (bottom of the main page on iPhone, top on iPad): `vibration` shows Haptics under General,
  `cookie` shows Hide Cookie Pop-ups under Privacy & Security; a result opens its page, the edge swipe comes back to
  the same results, Cancel brings the sections back, nonsense shows No Results. Signed out, `workspace` finds nothing.
- `sim` Settings page icons are accent outlines without tiles; Appearance > Accent Color Purple turns them purple at once.
- `sim` Accent Color System, dark: icons, links and the loading line are white, switches on are green, What's New Continue is white with dark text; light: the same in black.
- `sim` **(was broken)** Accent Color System in dark, then Pine: swipe left a row in Extensions, History, Bookmarks,
  Downloads and Archived Tabs. Delete is red with a trash icon. It took the accent, so with System it was blank white.
- `sim` Search > Search Engine Kagi: typing shows Kagi Suggestions. Add Search Engine: an address without `%s` says
  DuckDuckGo is used meanwhile; `https://html.duckduckgo.com/html/?q=%s` with `fir & tree #1` searches for exactly
  that. Going back with no address drops the new engine, also with the name field still focused and when the whole
  Settings sheet is swiped away. Delete with a field focused leaves the next engine as it was. In Russian the footers fit.
- `sim` Quick search, sheet and Start Page bar: `wiki` and a space turn into a Wikipedia chip in place of the magnifier
  and leave the field empty ("Search Wikipedia"); `fir` then shows "fir, Search Wikipedia" and opens Wikipedia.
  Tapping the chip puts `wiki ` back as text and the search goes to the default engine; `b 52 bomber` that way
  searches DuckDuckGo, not Bing. Clear removes the chip. A long engine name is cut short. `yt fir` stays text until
  YouTube's Quick Search is on. An added engine (`oh`, `https://oceanhero.today/web?q=%s`) works as a chip and as the
  default; deleting it while it is the default goes back to DuckDuckGo.
- `phone` Typing `g` and a space quickly, then the query: the `g` never stays in the text next to the chip.
- `sim` **(was broken)** iPhone on its side, and upright at the largest text size: every onboarding page scrolls to its
  end and still turns with a swipe.
- `sim` **(was broken)** With Reduce Motion, the Intelligence Search page shows its finished answer.
- `sim` **(was broken)** Settings search finds "downloads", "general", "What's New" (typed with the keyboard's own
  curly apostrophe) and "Show Onboarding".
- `sim` **(was broken)** History search finds a page older than the newest 300. Deleting a row that stands for several
  addresses removes it for good; a page the search did not find stays.

## iPad

- `sim` **(was broken)** On a full-screen iPad, the search sheet and the page menu show all their content. They used
  phone heights in a centered sheet and were cut short.
- `sim` **(was broken)** In landscape, deck cards and grid cells show the page from its top-left corner, not its middle.
- `sim` With a keyboard: Command-T opens new-tab search, Command-L edits the address, Command-W closes the tab,
  Control-Tab moves to the next tab in the workspace. None of them act while Fir or a private tab is locked.
- `sim` Fir opens only one window: two would share one browser, and the lock covers one window.
- `sim` In Split View beside another app, Fir in a narrow column behaves as on an iPhone.
- `sim` Full-width iPad, upright and on its side: the bar is a toolbar across the top, back and forward left, the
  address centered on the screen, + and tabs right. The band behind it takes the page's theme colour (dark on
  GitHub, light on Wikipedia), hides content scrolled under it, and its glass stays dark on GitHub after the deck.
  With several tabs, scrolling down slides the tab strip up under the address as the band shrinks to the pill.
- `sim` Full-width iPad, upright too: a Zen workspace's essentials and pins stand in a column left of the deck or grid,
  with the star/pin switch on top. A page opened from a card shrinks back onto it.
- `sim` **(was broken)** Relaunch with one tab in front, then tap another in the tab strip: its picture shows until the
  page paints. It showed white for about 2.5 s.

- `sim` **(was crashing)** On iPad, Share from the toolbar and from the page menu opens the share sheet. It crashed the
  app: an unanchored popover.
- `sim` **(was crashing)** On iPad, install Dark Reader and open Extension Settings (its popup): it shows centred. It
  crashed the app the same way.
- `sim` **(was broken)** With the search sheet open, turn the iPad or resize the window: the page behind follows.
- `sim` **(was broken)** With a keyboard: Command-W, Command-R and Control-Tab do nothing to the page behind Settings or
  an open search.

## iPhone Duo and landscape

Record each Duo screen on its own: `xcrun simctl io <udid> recordVideo --display=<display UUID>` (outer: `--display=1`).

- `sim` On both Duo screens, the wide inner one included, the camera column holds + and Tabs on a page, and Settings
  and + in the tab overview; the page stops at the column, as the HIG asks. Back and Forward sit in the
  column above +, the address bar has none, and both of the tab overview's column buttons respond.
- `sim` **(was broken)** On the Duo, shrinking a page into its card and opening it again lands without a sideways
  jump at the end, and nothing is drawn over the camera column.
- `sim` **(was broken)** Lifting a page on the Duo: the next card slides in from the column's edge, slides back out
  when the lift is called off, and no grey strip appears as the tab overview takes over.
- `sim` **(was broken)** Shrinking a page into its card and opening it again shows no black strip below the page, on
  the Duo's inner screen and on an iPhone on its side, in Cards and in Grid.
- `sim` In the tab overview on an iPhone on its side, Settings sits at the left of the bottom bar, and its sheet zooms
  out of that button and back into it.
- `sim` **(was broken)** On the Duo outer screen the camera column takes the page's colour, dark and light, and the
  error page's; a blank tab keeps the start page's grey.
- `sim` **(was broken)** A blank tab's sprig sits a little above the middle on both Duo screens, as on an iPhone, and
  at the same place in its card. It used to sit low on the outer screen and off the inner one.
- `sim` Settings > General > Full-Width Pages shows only on the Duo and starts on. On: pages and the start page run under the
  camera column, and so do the deck's cards; + and Tabs (Settings and + on the deck) float over them, the bottom bars
  stay clear of the column, and shrinking into the deck and back has no jump. Off: page and deck stop at the column.
- `sim` **(was broken)** On the Duo, shrinking a light page (Wikipedia) into the deck shows the deck behind it, not
  the page's colour over the whole screen until it lands.
- `sim` Grid on the Duo's open screen: three wide, page-shaped cells per row, as in Safari; a page opens from its cell
  and shrinks back into it without a jump.

## Accessibility and layout

- `sim` Reduce Motion on: no zoom sheets, no screen recess behind search, and pages switch to the tab overview at once.
- `sim` Light and dark appearance both look right on the page, both tab overviews, and the sheets.
- `sim` Landscape: the bar moves to the top and the tab strip shows.
- `sim` **(was broken)** Landscape with more tabs than fit: the strip's chips, favicons included, end at its capsule.
- `sim` Landscape strip: one tab shows no strip; two to four tabs share its whole width, titles centred; more scroll.
- `sim` **(was broken)** iPhone on its side, Cards: cards slide to the screen's edges, not cut at the side safe areas; the bar and buttons stay inside. Grid stays inside.
- `sim` **(was broken)** iPhone on its side: opening a card and going back to the overview show no white side stripes, and neither a web page nor the start page jumps at either end (start page mode and search sheet mode).
- `sim` Larger Dynamic Type sizes don't break the bar or the grid titles.
- `sim` In Russian and German (launch argument `-AppleLanguages (ru)` or `(de)`), onboarding, the page menu and every
  settings page show no English, and long lines wrap instead of being cut. New interface text goes into the catalogs with
  `scripts/sync-strings.sh` after a simulator build.
- `sim` **(open)** VoiceOver: after a bar swipe the Tabs button's element spans the whole glass bar, so activating it
  edits the address instead of showing the tabs. The UI tests tap the menu's inner button to step around it.
