# Design

## Context

`BrowserTab.observe` (`Fir/BrowserModel.swift`) gives every web view a `UIRefreshControl` that calls `reload()`. It also adds `panChanged` as a target of the scroll view's pan gesture, which tracks `isTouching`. `unload` removes both. The web view's scroll view uses `contentInsetAdjustmentBehavior = .never`, and the bar's space comes from `obscuredContentInsets` (set by `WebHost` in `Fir/BrowserView.swift`). The page top on an iPad, under the top toolbar, is therefore `obscuredContentInsets.top`, not 0.

New Tab from a page goes through `PageView.newTab(private:)`, then `onNewTab` (`startNewTab` in `BrowserView`). Close Tab in the tabs menu calls `browser.close(browser.selected)`, which unloads a Zen folder's tab instead. The `haptic(_:trigger:when:)` view modifier in `Fir/Settings.swift` already honours the Haptics setting.

## Goals / Non-Goals

**Goals:**
- One gesture that reloads, opens a new tab or closes the tab, and feels as direct as the system pull to refresh.
- Reuse the existing New Tab and Close Tab paths, so private-tab, default-workspace and Zen folder rules hold with no new branches.

**Non-Goals:**
- No VoiceOver gesture of its own. All three actions stay on the bar and in the menus.
- No pull actions in the deck, the grid, sheets or the start page. The deck's own pull-down on a card stays as it is.
- No change to WebKit's back and forward swipe or to Swipe Anywhere.

## Decisions

**The tab measures the pull; the page view draws and acts.** `BrowserTab` keeps reading the scroll view's pan in `panChanged`. While the setting is on and the pan began with the page at its top, the tab publishes the pull state as an observed value: pull distance, horizontal travel, and the pick. On `.ended` past the threshold it publishes the picked action as a one-shot release. `PageView` draws the row from that state and performs the release through `onNewTab` and `browser.close(tab)`, the same calls as the bar's New Tab button and the tabs menu's Close Tab. A release counts only on the tab in front, so a tab switched away mid-pull does not act when it comes back. Rejected: performing actions inside `BrowserTab`. New Tab needs the view's `startNewTab` (sheet or start page, slide-in), which the model cannot reach.

**The whole page moves down; the row sits in the strip above it.** A scroll view's bounce leaves fixed headers in place, so anything drawn in the bounce gap covered them (dtf.ru). Instead, while a pull is active, `trackPull` holds the content offset at the top and `PageView` moves the whole web view down, fixed headers too. The strip it opens above is filled with the page's top colour (`toolbarFill`), and the row sits in it, never over the page. The pull counts only if the pan began at the top. Distance is the finger's travel, rubber-banded like a bounce: `(1 - 1 / (dy * 0.55 / height + 1)) * height`. The threshold is 60 pt of distance, about 115 pt of finger travel. The pick moves one step for 60 pt of sideways travel, with 12 pt of hysteresis so a wobble does not tick. Pushing back under the threshold disarms the gesture; letting go then does nothing.

**Letting go pops the picked button, then acts.** The picked button scales to 1.2 with a bouncy spring, so the choice reads as taken. Reload reloads at once, turns its arrow once and springs the page back after 0.45 s; the bar's progress line shows the load. The first version held the page until the load ended, up to 3.6 s, which read as a slow reload. New Tab springs the page back, then acts: acting at once left the row under the new-tab sheet's screen snapshot. Close Tab takes a WebKit snapshot of the page while the button pops, closes the tab so the neighbour shows at once, and flies the snapshot up, shrinking as a deck card closes, over 0.25 s with an ease-in, the deck's time but starting from rest, and fading over 900 pt, so it is seen lifting off. The deck's own 0.25 s spring and 320 pt fade, tried first, were gone before the owner could tell what happened. The snapshot is drawn above the page layer, which hides itself during the close. Without a snapshot the live page flies and the deck shows under it until the close. A private tab never gets a snapshot: closing the last private tab leaves the private space at once, which drops the app switcher's private cover while the picture is still on screen. The settle is tied to its tab and to its own pull.

**The pull replaces `UIRefreshControl` while the setting is on.** Rejected: keeping the control and adding the side actions next to it. The control only reloads and draws its own spinner over the row.

**Pull detection stays on the scroll view, not in a new recognizer.** A second pan recognizer would compete with WebKit's own gestures, Swipe Anywhere and page touch handlers. The scroll view's pan already wins the vertical drag. Once it locks to the vertical axis, its `location(in:)` and `translation(in:)` stop moving sideways too, so the finger's x comes from `location(ofTouch: 0, in: nil)`, which still follows the touch. With the setting on, the scroll view gets `alwaysBounceVertical = true`, so short pages can still be pulled, as `UIRefreshControl` allowed.

**A revealed row, as Mail reveals its search field.** No Apple app picks among actions by pulling, and growing a pill out of the Dynamic Island imitated system UI and read as fake. The closest native patterns are the search field hidden above a list in Mail, Notes and Messages, and picking by sliding over a menu or segmented control. So `PageView` centres three plain 64x40 buttons in the strip, clipped by it: SF Symbols `plus`, `arrow.clockwise`, `xmark`, or `moon.zzz` for a Zen folder tab. They fade in and grow from 0.8 as the strip opens, and take the strip's light or dark scheme. Before the threshold the pick is only a bolder, primary symbol. Past it a plain `.regular` glass capsule, as under a picker's selected segment, grows in under the pick, with a medium impact haptic, as the system pull to refresh taps at its trigger point; the capsule slides with `matchedGeometryEffect` and `.snappy`. While a capsule always showed, the owner could not tell whether letting go would act. Rejected: any accent colour, on the capsule or the symbol. A tinted capsule read as a flat coloured button, not glass, on the plain strip, and the capsule alone already says the action is armed. Rejected: a white tint on the capsule, which read as a white button and ignored the dark scheme. With Reduce Motion the pick does not slide. A pull called off springs back over 0.3 s. The row takes no touches; haptics use `.haptic(.selection, trigger: pick)`; each button carries an accessibility label, and the row is hidden from VoiceOver while no pull is active.

The first version had three separate 44 pt glass circles that faded in with pull distance. On the phone they sat on top of dtf.ru's fixed header: fixed headers do not move with the bounce, so there is no empty gap to draw in. Half-faded, the small circles let the header show through and read as clutter. The owner then chose a glass pill, which still covered content until the page moved down; growing it out of the Dynamic Island looked non-native, so the row replaced it. Rejected: a fade tied to distance, for the same see-through reason. Rejected: `GlassEffectContainer`, which caused zoom-morph trouble in the bar before.

**The setting switches the mechanism per web view.** `SettingsKey.pullDownActions` defaults to true. `observe` installs `UIRefreshControl` only when it is off. An `onChange` of the stored value walks the loaded web views (`existingWebView`, so no unloaded tab is created) and swaps the refresh control and `alwaysBounceVertical`. The switch lives in `TabsSettingsView`, in its own section with a footer explaining the three actions.

## Risks / Trade-offs

- [A page that handles touch moves itself, such as a map, may still see the pull as its own drag.] Accepted: the system refresh control behaves the same way there.
- [While the page is moved down, its bottom 60 pt is off screen.] Only for the length of a reload.
- [Close Tab by accident is destructive.] It needs a deliberate sideways move past the threshold, and the closed tab is in Recently Closed and Undo as from the menu.
- [Fixed headers on a flick to the top depend on the bottom inset at the bounce (web-content: Fixed headers survive a flick to the top).] The pull changes no insets and moves the page with an offset, so that rule is untouched. Check dtf.ru on the phone.
- [Sideways travel during the pull might start WebKit's edge swipe if the pull starts at the screen edge.] The scroll view's pan has already begun, so the edge swipe should fail. Check it on the simulator from 4 pt off the edge.
- [Simulator touches can misreport gestures.] Final feel, haptics and thresholds are judged on the phone.

## Migration Plan

None. The setting defaults to on, and nothing is stored apart from the switch.
