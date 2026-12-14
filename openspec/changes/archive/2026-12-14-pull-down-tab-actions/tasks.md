# Tasks

## 1. Pull tracking in the tab

- [x] 1.1 Add `SettingsKey.pullDownActions` (default true) and, in `BrowserTab.observe`, install `UIRefreshControl` only when it is off and set `alwaysBounceVertical` when it is on; verify by building and pulling a short page on the simulator with the setting on and off.
- [x] 1.2 Extend `panChanged` to publish pull distance, pick (new tab, reload, close) with hysteresis, armed state and a one-shot release on `.ended` past the threshold, counting only pans that begin at the page top; verify on the simulator with a temporary dbg log that a flick into the top bounce, a called-off pull and each pick report as specified, then remove the log.

## 2. Row and actions on the page

- [x] 2.1 Draw the action row in `PageView` in the strip above the moved-down page, with symbols (unload symbol for a Zen folder tab), a sliding glass drop on the pick, a fade-in as the strip opens, selection haptics through `haptic`, and Reduce Motion without the slide; verify with simulator screenshots of each pick on iPhone and iPad.
- [x] 2.2 Perform the release through `onNewTab` and `browser.close(tab)`; verify on the simulator: straight pull reloads, left opens a new tab in sheet and start-page modes, right closes and shows the neighbour, a private page opens a private tab, and a called-off pull does nothing (recorded with the animation-check finish/call-off/flick captures).
- [x] 2.3 Add the accessibility labels and Localizable.xcstrings entries for the row in all shipped languages; verify the strings file parses and the build succeeds.

## 3. Setting

- [x] 3.1 Add the Pull-Down Actions switch with footer to `TabsSettingsView` and apply changes to loaded web views at once through `existingWebView`; add its strings in all shipped languages; verify that switching it off on the simulator brings back the system spinner on an already open tab without reopening it.

## 4. Checks

- [x] 4.1 Add the gesture cases (each pick, call-off, private page, Zen folder tab, setting off, edge start) to `docs/regression-checklist.md`; verify they are listed under the web-content area.
- [x] 4.2 Run /code-review and fir-security-reviewer on the change and fix what they confirm; verify both reports are addressed.

## Workflow follow-up

- Archive the change with synced specs and commit it in one commit, without dbg code.
- Judge thresholds, haptics and the fixed-header flick on the phone.
