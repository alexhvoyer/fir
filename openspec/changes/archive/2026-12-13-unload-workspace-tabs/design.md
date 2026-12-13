# Design

## Context

A `BrowserTab` makes its `WKWebView` lazily: a restored tab has none until `loadIfNeeded()` runs on selection, and code that visits every tab uses `existingWebView` so it does not make them. Until a new web view paints, `hasPainted` is false and the tab's saved snapshot stands in. `WebHost` keeps every opened tab's web view in one container. It drops views whose tab no longer has one, and takes hidden views out of the window after 60 seconds. Today the only unload is for a Zen folder tab: `BrowserModel.unload(_:to:url:inPlace:)` replaces the tab object with a fresh one built from the folder record, keeping the id. That fresh tab starts at the folder's address with no history. Sessions on disk hold no history, so a relaunch restores every tab without Back and Forward.

## Goals / Non-Goals

**Goals:**
- Free the memory of a workspace's background tabs in one action, without anything visible changing in the deck.
- Bring an unloaded tab back with its history within the same launch.

**Non-Goals:**
- Saving history to disk, so it would survive a relaunch.
- Unloading automatically, by age or under memory pressure.
- Changing the single-tab Unload Tab or the folder's Unload Opened Tabs.

## Decisions

**Unload in place, not by replacing the tab.** `BrowserTab` gains `unload()`. It saves `webView.interactionState`, stops loading, takes the view out of its superview, and invalidates the KVO observations. It clears the view's delegates, gesture targets and refresh control, then sets `loadedWebView` to nil. The tab keeps its id, page title, `pageURL` and snapshot. It sets `pendingURL` to its address, so `loadIfNeeded()` knows to load and `wasOpened` stays true. Page state that only a live view has (`hasPainted`, `isLoading`, progress, `canGoBack`, `canGoForward`) is reset. Alternative: replace the object, as the folder unload does. Rejected, because every property (pins, tile, local folder, opener, extension tab identity, last viewed) would have to be copied by hand, and a missed one is a silent bug.

**History through `interactionState`.** `loadIfNeeded()` checks for a saved state first. If there is one, it sets `webView.interactionState` on the new web view in place of `load(URLRequest:)`, then drops the state. It records `requestedURL` as a load does, so a restore that fails keeps the address. The state stays in memory only (`@ObservationIgnored`). Alternative: keep the back list's URLs and load them in turn. Rejected, because WebKit's list can't be rebuilt that way and each step would load a page.

**Which tabs.** `BrowserModel.unloadOthers(in:)` takes `tabs(in:)` of the workspace, skips the selected tab, tabs with no `existingWebView` and tabs with no snapshot (the card would go blank, and the tab would read as never opened), and calls `stopMediaCapture(of:)` on the rest before `unload()`. Zen folder tabs take the same path and keep their page. Their own Unload Tab still resets them to the folder's address. The session is saved once at the end. The menu item's visibility uses the same filter, so it shows only when the action would do something.

**Menu item.** In the tabs-button menu, above Close All N Tabs: `Button("Unload Other Tabs", systemImage: "moon.zzz")`, not destructive, hidden for the Private workspace. No toast: nothing in the deck changes, and the action needs no undo.

## Risks / Trade-offs

- [Something keeps a strong reference to the old web view, so memory isn't freed] -> `ContentBlocker`, `PasswordAutofill`, `CameraClearance` and the extension controller attach to each view. Check with a dbg weak reference that the view deallocates, and count the simulator's WebContent processes before and after.
- [A view lookup through `tab.webView` makes a new view at once] -> the Allow on site toggle in an add-on's page calls `tab.webView.reload()` on the tab in front only, which is never unloaded. Grep for other `.webView` uses that loop over tabs before finishing.
- [Media in a background tab stops] -> intended: the user asked to unload. Camera and microphone end first, as on close.
- [An address that can't load, such as an error page or a file] -> `loadIfNeeded()` ignores a `pendingURL` that `isLoadable` rejects. Skip such tabs in `unloadOthers` so their live page is not thrown away for nothing.
- [Unloading during a transition or with the deck open] -> the selected tab is never touched. Check from the page and from the deck.

## Migration Plan

None: nothing is stored, and older sessions restore as before.
