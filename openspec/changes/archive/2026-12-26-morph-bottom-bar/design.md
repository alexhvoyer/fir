# Design

## Context

The page's bar (`PageView.bottomBar`) lies over the page and the deck. The overview's bar is inside the deck, under the page. Both are 48 pt high in the same place.

## Decisions

- **The page's own bar morphs.** It is already above the page and holds the address, its buttons and their state. The overview's bar takes over once the page is gone, with the same picture. Rejected: a third bar drawn over both for the transition, because it would have to copy the address bar's configurable buttons and its glass would appear anew.
- **One glass shape, not several views.** The address capsule's glass takes a shape made of round blobs joined by necks. With no gap between them it returns the plain capsule path, so a bar at rest looks as before. Rejected: `GlassEffectContainer`, see the proposal.
- **Two values.** The glass follows `progress`, eased and done by 0.34 of it, so it has landed before the page has and the drops already hold the symbols apart as they swap. The content follows a yes/no value, true past the point where letting go opens the overview. It has its own quarter of a second, and none when the change itself has none (opening a page starts from the overview's look at once). Rejected: content that follows the finger, because half-faded symbols of both bars lay over each other in a slow drag.
- **What the overview shows** (labels, whether More is there) is reported by the deck when it changes, not worked out twice. While a page opens it holds still: a workspace's first tab adds the More button, and its drop popped into the moving bar.
- **Hidden is 0.002, not 0.** A view at opacity 0 inside interactive glass is taken out of the glass. Put back while a finger presses the glass, it kept the pressed size for good.
- **The switcher's copy has its final width from the start.** Sized by the glass, its text shrank to nothing as a tab swipe took the capsule away. That animation never ended, so the swipe's completion never came and the page stayed in its transition look.
- **Touches.** Once the page is let go and its bar shows the overview's symbols, it lets touches through to the real overview bar. The switch for that sits after the bar's gesture: before it, the gesture still caught them.
- **A lift during a swipe's landing lands first.** Otherwise the tab that was leaving went up to the overview.
- **Private's overview is always dark**, so the bar takes the dark scheme with the symbols, not in one frame at the end.

## Risks

- A glass shape that changes every frame may cost frames. Only the phone can show it.
- The switch from one bar to the other must not be visible: checked by comparing the frames around it.
