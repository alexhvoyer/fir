# Tasks

## 1. Model

- [x] 1.1 Add `SettingsKey.defaultWorkspace`, `BrowserModel.defaultSpace` (in effect only while `zenSpaceIDs` lists it); verify by build and by logging both values with and without Zen data on the signed-in simulator
- [x] 1.2 Route the nil paths (`openLink`, add-on tab opens, `leavePrivate`, Close All fallback) and tabs sent from Zen through `defaultSpace`; verify a link opened through Fir's open URL (`simctl openurl` with `firbrowser://open`, as Open in Fir does) lands in the default with Private and another workspace in front
- [x] 1.3 Add `adoptLocalTabs()` and run it on picking, on `zenSpaceIDs` change and after restore, clearing local folder and pin ties; verify that local tabs, including a pinned one and a folder's, become loose cards in the default, in order, and that the pins list survives clearing the default

## 2. Settings and switcher

- [x] 2.1 Add the Default Workspace `Picker` with footer and the move confirmation to `WorkspacesSettingsView`, with strings in `Fir/Localizable.xcstrings`; verify that Cancel keeps None and nothing moves, and that confirming moves the tabs
- [x] 2.2 Put the default right after Private in `switcherItems` and drop the "N Tabs" item while it is in effect; verify both on the simulator, and that picking None brings the section back
- [x] 2.3 Add regression checks to `docs/regression-checklist.md` (pick a default with local tabs, link with Private in front, None restores the section); verify they read as runnable steps

## 3. Integration

- [x] 3.1 Run the whole flow in a test workspace on the signed-in simulator, without touching Default Workspace's real tabs, and the clean simulator's None path; verify nothing changes there with None
- [x] 3.2 Run /code-review and fir-security-reviewer (external links, private tabs) and fix the findings

## Workflow follow-up

- Archive the change, syncing both delta specs, in the same commit as the code.
