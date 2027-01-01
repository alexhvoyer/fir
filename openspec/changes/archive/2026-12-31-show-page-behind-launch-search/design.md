# Design

## Context

Search asked for by the launch opens in the first update of the root view. `PanelRecess` and `ScreenRecess` picture the screen with `snapshotView(afterScreenUpdates: false)`, which has nothing to picture yet.

## Decisions

- The root view notes when its first pass is over. Until then the search sheet does not picture the screen; it does so right after.
- Opened before that, the panel is laid out and focused at once but rises on the keyboard's show notice, and pictures the page at that moment. A hardware keyboard shows none, so it rises after 0.8 s at the latest. Search opened later rises on arrival, as before.
- While Fir is locked no picture is taken: it would be of the lock, and stay behind search after unlocking.
- Closing search fades the picture into the page over the last 0.2 s. After a launch the page reloads under its picture, so the two can differ, and removing the picture at once was a jump in one frame.

## Alternatives

Timings from the start of the icon's animation, on a simulator:

| | First content | Search settled |
| --- | --- | --- |
| Before | 2.7-2.9 s | 3.1-3.3 s |
| Open search one pass later | 2.0-2.1 s | 3.2-3.4 s |
| Chosen | 2.1 s | 3.2 s |

- Opening search one pass later was rejected: the keyboard, which takes longest, was asked for later too.
- Building the tab deck after the launch was rejected: about 0.05 s on a simulator, for a deck that is missing if the user lifts the page at once.

## Risks

The gain on a phone is not measured yet. A simulator loads code far more slowly.
