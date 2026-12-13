# Design

## Context

The controls live in the widget extension (`FirWidget/Controls.swift`) and name intents compiled into both targets (`Shared/NewTabIntents.swift`). The app runs the intent and passes a private-or-not flag through `PendingRequest`, which `FirApp` turns into `browser.searchRequested` (`.tab` or `.privateTab`). `BrowserView.openSearch` then always sets `search = .newTab(space:)`, so New Tab opens the search sheet whatever the style. A new tab that follows the style already exists as `BrowserView.startNewTab`, which the bar and the deck use: the search sheet in Search Sheet style, `browser.open(nil)` or a slide-in blank tab in Start Page style.

## Goals / Non-Goals

**Goals:**
- One request path for all three controls, ending in code the bar already uses.
- Controls already placed keep working after the update.

**Non-Goals:**
- Command-T and the New Private Tab quick action stay on the search sheet. The New Tab quick action follows the control (owner's choice after review), mapped to `.newTab` in `FirApp`.
- No Fir-branded control glyph (see Decisions).

## Decisions

**The request carries three kinds.** `NewTabRequest.requests` becomes `PendingRequest<Kind>` with `search`, `tab` and `privateTab`, in place of a Bool. `SearchIntent` sends `.search`, `NewTabIntent` sends `.tab`, and `NewPrivateTabIntent` sends `.privateTab`. Alternative: a second `PendingRequest` for search. Rejected, because one launch could then deliver two requests in either order.

**The app gets a style-following request.** `BrowserModel.SearchRequest` gains `newTab`, meaning a new tab as the New Tab style has it. The controls map `.search` to the existing `.tab`, so Command-T and the Search control share one path. In `openSearch`, `.newTab` leaves the private space the same way `.tab` does, then calls `startNewTab()`. If a search, inline or in the sheet, is already open, it falls back to `search = .newTab(space:)` so the open search switches in place, as other requests do. Alternative: open the start page directly with `browser.open(nil)`. Rejected, because `startNewTab` already chooses between the slide-in and the deck path, and a copy would drift.

**Kinds and symbols.** New Tab keeps `dev.khvoynitsky.browser.control.newTab`. Search gets `dev.khvoynitsky.browser.control.search`. Symbols: `magnifyingglass` for Search, `plus.square.on.square` for New Tab, `eyes` unchanged for private. The intent is titled "Open Search", so in Shortcuts it is not confused with the Spotlight intent "Search in Fir"; the control's label is "Search".

**No custom sprig glyph for now.** A control shows only an SF Symbol or a custom symbol asset. Drawing the sprig as a custom symbol would brand the control, but needs a symbol template made by hand. That is left for later if the system symbols still look wrong on the phone.

## Risks / Trade-offs

- [A request arriving while the page is hidden behind the deck or mid-transition] -> `startNewTab` already handles the deck (`pageShown == false`) and the bar calls it in the same states. Check it on the phone from the deck.
- [Users who placed New Tab for search, in Start Page style] -> they now get the start page. That is the intended split; they can add the Search control.
- [Widget extension caches the old control description] -> the kind is unchanged, so only the symbol and description refresh. A reinstall shows them.
