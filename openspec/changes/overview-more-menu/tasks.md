# Tasks

## 1. More menu

- [x] 1.1 Replace `foldersButton` with `moreButton` in `Fir/TabSwitcherView.swift`: actions, divider, folders; visibility flag; accessibility identifier `overviewMore`. Verify: builds; strings check passes.
- [x] 1.2 Bottom bar and Duo column: More in the folders button's place in the bar; column order Settings, More, +. Verify: screenshots upright and on the Duo simulator layout if available.

## 2. Check

- [x] 2.1 On the clean simulator: a workspace without folders shows More with Close All; Unload Other Tabs unloads; Close All closes as from +; a workspace with folders lists them after the actions and jumping still works; another device's page hides the button with a scale and fade. Verify: screenshots.
- [x] 2.3 Card menu: front card only, one opaque card with no copy behind it, nothing left over an opening page, a swiped deck or a closed tab. Verify: simulator recordings before and after.
- [x] 2.4 Right after a button's menu closes: a page opened, Private, and a page closed to the deck show no copy of that button. Verify: simulator recordings before and after.
- [x] 2.2 /code-review on the change; UI smoke when the owner asks for a TestFlight build.
