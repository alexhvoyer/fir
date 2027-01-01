# Proposal

## Why

The owner sent two phone recordings: the start feels slow, there seems to be a hitch on a cold launch, and the background behind search is always black.

With Open Search at Launch on, Fir takes the picture of the page that steps back behind search before the launch has drawn a frame. The picture is black and covers a page that is ready. The panel also starts to rise while iOS is still loading its first keyboard, freezes for about 0.13 s and then jumps.

## What Changes

- At launch the page shows as soon as it is drawn, and search opens over it. The page steps back behind search as it does later.
- At launch the panel starts to rise with the keyboard, not before it.
- The audio session is set up off the main thread.

Out of scope: the wait for the first keyboard itself, which a profile showed to be inside iOS.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `search-and-new-tab`: what stands behind search opened by the launch, and when the panel rises.

## Impact

`Fir/BrowserView.swift`, `Fir/NewTabView.swift`, `Fir/FirApp.swift`, `FirUITests/SmokeTests.swift`, `docs/regression-checklist.md`.
