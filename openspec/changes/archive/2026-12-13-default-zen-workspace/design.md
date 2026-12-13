# Design

## Context

A tab's workspace is its `spaceID`. nil means this iPhone's own tabs, `BrowserModel.privateSpace` means Private, and any other value is a Zen workspace id. Every non-private tab uses the default `WKWebsiteDataStore`. A tab can therefore change workspace by changing `spaceID`, keeping its cookies and history.

Several paths create tabs among this iPhone's own tabs with an explicit `nil`:
- `openLink` for links from other apps, Open in Fir and Spotlight, when a private tab is in front;
- add-on `openNewTab` and `leave(to:)` in `Extensions.swift`;
- `leavePrivate`;
- the Close All fallback (`appendBlank(in: nil)`).

Tabs sent from Zen go through `openInBackground` and `openLink` in `FirApp`.

The switcher builds its items in `TabSwitcherView.switcherItems`: Private, "N Tabs", the Zen workspaces, devices, then orphans. `browser.zenSpaceIDs` (added by clear-zen-workspace) already mirrors the workspaces Zen lists. It comes from cached sync data at launch, so it is known before the first link of a cold launch.

## Goals / Non-Goals

**Goals:**
- One model-level answer to "where does a tab go that has no workspace of its own".
- The invariant: while a default is in effect, no regular tab has `spaceID == nil`.

**Non-Goals:**
- Choosing where a new tab opens from + or the search sheet: those follow the deck's workspace, as today.
- Restoring the moved tabs when the default is cleared.
- Turning local folders into Zen folders on the move. Move to Workspace already does that for anyone who wants it first.

## Decisions

**Stored id plus an "in effect" check.**
- The choice is a `UserDefaults` string under a new `SettingsKey.defaultWorkspace`.
- `BrowserModel.defaultSpace` returns it only when `zenSpaceIDs` contains it.
- When Zen stops listing the workspace, Fir behaves as with None, and the choice comes back on its own when the workspace returns. The choice is not cleared, because a transient empty sync or a sign-out would wipe it.
- Alternative rejected: clearing the stored id when the workspace disappears. It fails the cases where Zen data drops out and comes back.

**`defaultSpace` replaces the explicit nil.**
- `defaultSpace` is nil when no default is in effect, so it already means "this iPhone's tabs" then. No separate alias is needed.
- The listed paths call `open(url, in: defaultSpace)` instead of `in: nil`, and so do the two places that point the deck at this iPhone's tabs: a regular new tab from a private page, and a workspace that leaves the switcher.
- Closing the last tab, when it is private and nothing else is left, puts its blank replacement in `defaultSpace` too.
- `zenSpaceIDs` becomes observed, so the switcher and the Settings picker follow whether the default is in effect.
- `openLink` stops preferring the tab in front when a default is in effect: `defaultSpace ?? (selected.isPrivate ? nil : selected.spaceID)`.
- Tabs sent from Zen use the same rule.
- Alternative rejected: redirecting nil inside `open(_:in:)`. It would hide the rule from callers that legitimately mean "this iPhone's tabs", such as local folder moves.

**The move is a sweep.**
- `adoptLocalTabs()` sets each regular tab with nil `spaceID` to `defaultSpace`.
- It clears `localFolderID`, `localPinID` and `isPinned`, then prunes local folders and saves.
- It runs when the default comes into effect: on picking, on `zenSpaceIDs` change, and after restore.
- It also runs in every `save()`, so a tab reopened from Recently Closed or the archive, or brought back by Undo, never stays among the hidden tabs.
- The pins list is left untouched.
- If `browser.space` is nil, it becomes the default, so the deck does not show an empty hidden section.

**Confirmation in Settings.**
- The `Picker` writes through a binding.
- If this iPhone has regular tabs of its own, the binding holds the new value in `@State` and shows a native `.confirmationDialog`: "Move N Tabs to <name>".
- Cancel keeps the old value.
- The footer under the picker says what the default does.

**Switcher order.** `switcherItems` puts the default right after Private and drops the local item while a default is in effect. The Zen order in Settings and in Zen is untouched.

## Risks / Trade-offs

- [A cold-launch link before cached Zen data loads would land among this iPhone's tabs.] -> `adoptLocalTabs` runs when `zenSpaceIDs` arrives, so such a tab moves in a moment later. The cache is read before the scene shows, so this should not happen.
- [Moved tabs with an orphaned default after a sign-out show as "Other Tabs".] -> The same as any workspace tab today. Picking None does not change that.
- [Local pins seem lost while a default is set.] -> The footer says they return when the default is cleared.
