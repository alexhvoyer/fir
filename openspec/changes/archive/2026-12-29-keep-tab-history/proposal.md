# Proposal

## Why

A tester wrote: "Browsing history are lost on tabs. If a browse something on a tab, let's say Google, and keep googling, the next day I can't go back to my previous searches because they're gone. I can still look for my browsing history in the history section, but I would like to have the navigation in my tabs".

Fir's session file holds one address per tab. When iOS ends Fir in the background, the tab comes back on its last page with no Back or Forward.

## What Changes

- A regular tab keeps its Back and Forward across a relaunch.
- Private tabs still leave nothing on disk, and nothing is saved while Remember History is off.
- Clearing History also drops what is saved for the tabs used in the cleared time. Deleting one page does so for the tabs that hold it.
- A tab with a sent form in its list keeps its address only, because WebKit stores the form with it, passwords included.
- A page that comes back with its history is loaded afresh, not left as the cached copy.

Out of scope: history for tabs reopened from Recently Closed or Archived Tabs, which keep an address only; and removing entries from a page's Back list while it stays open, which WebKit has no public call for.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `web-content`: Back and Forward survive a relaunch.
- `workspaces-and-zen-sync`: an unloaded tab keeps its history past a relaunch.
- `security-and-privacy`: what tab history may be on disk, and when it goes.

## Impact

- `Fir/SessionStore.swift`, `Fir/BrowserModel.swift`, `Fir/HistoryView.swift`, `Fir/PrivacySettingsView.swift`, `Fir/FirApp.swift`.
- `project.yml`, `FirTests`, `FirUITests`, `docs/regression-checklist.md`.
- No new strings, settings or dependencies. Older session files still load.
