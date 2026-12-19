---
name: fir-motion
description: Rules for building Fir animations, transitions, sheets, gestures and hold timings so they are smooth on the first try - one element morphs instead of two swapping, no frame drops, no flashes, system timings, every gesture can be called off. Read before writing or changing any motion in Fir; measure the result with animation-check.
---

# Building motion in Fir

Each rule below comes from a fault the owner had to point out on a phone recording. Apply them while writing the
code, then prove the result with the `animation-check` skill: frames, not reasoning. Check `openspec/specs` and
memory for decisions already made about the element you touch; they win over these defaults.

## 1. One thing on screen is one thing in code

- Something that looks like a single object (a sheet, a card, a capsule) must be one view or one presentation from
  its first frame to its last. Never draw a placeholder and then present the real thing over it: the user sees two
  objects. The held-link peek was a drawn rectangle and the real sheet slid up over it; the fix was the real sheet
  at a small detent that then grows.
- When the content of a presentation changes mid-transition, keep its geometry. A new view with other detents snaps
  to them with no motion: start the new view at the old detent, then animate to the new one.
- Prefer the system's own morph or zoom where the spec says so; where the deck has its own transition, follow it.

## 2. Every visual property changes with the motion, never at once

- List everything that differs between the start and the end state: position, size, dimming, blur, corner radius,
  colour scheme, header colour. Each one must animate, or be identical at both ends.
- Sheet dimming: a peek with `presentationBackgroundInteraction(.enabled(upThrough:))` has no dimming; switching
  to a content view without it turned the dimming on in one frame. Keep the same setting until the detent moves,
  so the dimming grows with it.

## 3. Fading layered views flashes

- `.opacity` and `.transition(.opacity)` apply to each layer separately. An image and its dimming overlay fade
  apart, and the bare image shows through: a brighter flash. Put `.compositingGroup()` on the group that fades.
- In a crossfade, keep the old picture under the new one until the new one is opaque, or the background shows in
  the middle (a dip).

## 4. Keep the frame rate

- No `mask`, `clipShape` with blur, or `scaleEffect` animation on a live `WKWebView`: each forces an offscreen pass
  every frame. Use an overlay (a gradient over the edge), or a UIKit snapshot on Core Animation (`ScreenRecess`).
- Do not run heavy work (snapshots, sampling, layout of hidden tabs) during a transition. Sample before or after.
- The simulator hides drops: judge FPS only on the phone, and say so in the report.

## 5. Timings come from the system, not from a guess

- Match the platform reference. A held link: Safari shows its preview about 0.4 s into the hold; a shorter hold is
  a tap. Measure the reference on the simulator the same way as the change.
- A delegate that the system calls is not the moment the gesture commits. WebKit asks for a link's context menu
  about 0.18 s into a hold; acting on that ask made the sheet come at once and turned held taps into glances.
  Log the real times (`ContinuousClock` from touch down) before choosing a delay.
- Lively but short: most transitions finish in 0.25-0.45 s, and nothing waits for an animation to end.

## 6. Every gesture can be called off until it commits

- For each step of a hold or drag, write down what happens if the finger lifts, moves or is cancelled at that
  step. A lift while the sheet still peeked kept opening the page.
- A lift and a cancel differ: presenting a sheet cancels the page's touch, which is not the user letting go. Track
  `touchesEnded` separately.
- Nothing irreversible (navigation, history, a request) happens before the commit point.

## 7. Before saying it is done

1. Record the change and a control (the old build or the system's own version) with `animation-check`.
2. Check: no frame where something appears or disappears at once, no brightness spike, every property moves with the
   motion, the call-off path leaves the screen as it started.
3. Report the numbers, and name what only the phone can show (FPS, real finger timing, haptics).
