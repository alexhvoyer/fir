# Proposal

## Why

A TestFlight tester wrote: "Sometimes the inputs don't don't scroll up when you try to type. The screenshot is an example, but happen in many sites". The screenshot shows Google's AI Mode, a page as tall as the screen with its field at the end. Find on page had the same fault: a match at the end of a page stayed under the keyboard.

Fir sets a page's insets by hand and turns off the scroll view's own adjustment, so UIKit's room for the keyboard never reached the page. A page that cannot scroll further has nowhere to bring its field.

The owner also saw the system's find bar drawn over Fir's own bar once the keyboard was away.

## What Changes

- While a page's field or find on page holds the keyboard, the page scrolls far enough to clear it.
- Fir's bar at the bottom of the screen fades out while the find bar is up and comes back when it closes.

Out of scope: a morph between the two bars, because iOS draws the find bar in the keyboard's window.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `web-content`: room for the keyboard at the end of a page.
- `address-bar-and-page-sheet`: the bar gives way to the find bar.

## Impact

- A new `Fir/PageWebView.swift`, the web view of every tab.
- `Fir/BrowserModel.swift`, `Fir/BrowserView.swift`.
- `FirUITests` and `docs/regression-checklist.md`.
- No new strings, settings or dependencies.
