# Proposal

## Why

A tester asked for pull to refresh "as in Chrome". Chrome for iPhone shows three actions when the page is pulled down from its top: new tab, reload and close tab, picked by moving the finger sideways before letting go. Fir's pull only reloads. With the bar at the bottom, the new-tab and close-tab buttons are far from a thumb that is already on the page. The pull puts both under that thumb.

## What Changes

- Pulling a page down from its top moves the page down and reveals a row of three actions above it. From left to right they are New Tab (plus), Reload (arrow) and Close Tab (cross).
- Moving the finger sideways while the page is pulled picks an action. The picked symbol turns bold, and each change of pick gives a haptic tick. Past the threshold a clear glass capsule grows under it.
- Letting go past the pull threshold performs the picked action. A straight pull reloads, as it does now. Letting go before the threshold does nothing.
- New Tab and Close Tab do exactly what the bar's New Tab button and the menu's Close Tab do. A Zen folder tab unloads instead of closing, and its action shows the unload symbol.
- Settings > Tabs gets a Pull-Down Actions switch, on by default. Turning it off brings back the plain system pull to refresh.
- Custom drawing: iOS has no control that offers several actions on one pull. `UIRefreshControl` only reloads. The row is built from system parts: SF Symbols, system glass and system haptics.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `web-content`: adds the requirement for the pull-down actions on a page and its setting. No spec covered pull to refresh until now.

## Impact

- `Fir/BrowserModel.swift`: `BrowserTab.observe` installs either the `UIRefreshControl` or the pull tracking, depending on the setting. The tab reports pull distance, pick and release to the view.
- `Fir/BrowserView.swift`: `PageView` draws the row above the page and performs the action through the existing New Tab and Close Tab paths.
- `Fir/TabArchive.swift` (`TabsSettingsView`) and `Fir/Settings.swift`: the new switch and its key.
- `Fir/Localizable.xcstrings`: the switch title, its footer and the accessibility names, in all shipped languages.
- `docs/regression-checklist.md`: manual cases for the gesture.
- No change to navigation, private-tab rules, sync or stored data.
