# Design

## Context

A tab's web view has `contentInsetAdjustmentBehavior = .never`; Fir gives it `obscuredContentInsets` and the same scroll view insets for its own bars. WebKit knows about the keyboard and shrinks the visual viewport, but the scroll range does not grow.

## Decisions

- **The web view makes the room itself.** `PageWebView` listens for the keyboard's frame and is the one place that sets the insets, so the bar's inset animation and the keyboard cannot overwrite each other.
- **Only the scroll view's inset grows.** As an obscured inset the keyboard's height would lift fixed footers.
- **Only for a keyboard the page holds**: a field in the page is first responder, or the find bar is up. Fir's own search raises the keyboard over a page that must stay still.
- **Find is read from the keyboard's frame.** The find bar sits in the keyboard's window, so its coming and going arrives as a frame change. `isFindNavigatorVisible` alone is still true while the bar leaves.
- **Recomputed on layout** while there is room: the link sheet grows to full height after the keyboard's notice.

## Risks

- A page exactly as tall as the screen, opened in the link sheet at its resting height: the sheet and the page both grow after WebKit has scrolled to the field, and the field stays partly under the keyboard's bar. Known, not fixed here.
