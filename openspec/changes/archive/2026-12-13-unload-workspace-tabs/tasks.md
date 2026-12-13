# Tasks

## 1. Tab unload

- [x] 1.1 Add `BrowserTab.unload()` in `Fir/BrowserModel.swift`: save `interactionState`, tear the web view down (loading, superview, KVO, delegates, gesture targets, refresh control), set `pendingURL`, reset live page state. Verify by building, and with a temporary dbg weak reference that the old web view deallocates after `unload()`.
- [x] 1.2 Make `loadIfNeeded()` restore a saved `interactionState` in place of loading the URL, recording `requestedURL` first. Verify on the clean simulator: visit three pages in a tab, unload it through a temporary dbg call, open it, and Back leads to the two pages before.

## 2. Workspace action

- [x] 2.1 Add `BrowserModel.unloadOthers(in:)` and a matching check for whether anything would unload: skip the selected tab, tabs with no web view, and tabs whose address isn't loadable; end camera and microphone first; save once. Verify on the clean simulator that the count of WebContent processes for the simulator drops after the call.
- [x] 2.2 Add Unload Other Tabs (`moon.zzz`) above Close All N Tabs in the tabs-button menu, shown only when the check passes and not in Private. Add translations (de, es, fr, it, pt-BR, ru) to `Fir/Localizable.xcstrings`. Verify the spec scenarios on the clean simulator, including a Zen-folder-free workspace and Private, and that the string check passes.

## 3. Checks

- [x] 3.1 Grep for `.webView` uses that visit tabs other than the selected one and could recreate an unloaded tab's view; switch any to `existingWebView`. Verify by listing the uses checked in the commit message.
- [x] 3.2 Add the action to `docs/regression-checklist.md` (deck pictures stay, Back restored, Private has no item), with a phone check of memory in Xcode's gauge. Verify the checklist names those three checks.
- [x] 3.3 Remove every dbg line added for this change, run `/code-review` on the diff and the fir-security-reviewer agent (restored pages and the address bar). Verify no dbg lines remain and no important findings are open.

## Workflow follow-up

- Check memory on the phone with many tabs in one workspace.
- Archive the change once it is committed, so the main spec picks up the delta.
