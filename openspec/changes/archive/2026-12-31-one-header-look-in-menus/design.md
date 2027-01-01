## Context

UIKit raises a sheet from a swipe on its list only while the list can't scroll or sits at its start. With text large enough to pass the sheet's cap, the list could scroll at the medium height too. The address was a `safeAreaInset`, which gets no scroll edge effect.

## Goals / Non-Goals

**Goals:** one meaning per swipe; the same header look in every menu.

**Non-Goals:** the link sheet's header, which lies over a web page and takes its colour; the tab overview, whose glass buttons keep the soft effect.

## Decisions

- Scroll is on at the top height only, and wherever the sheet has a single height (iPad card, iPhone on its side).
- `safeAreaBar` with the automatic style. The Human Interface Guidelines prefer it, and it draws the same band and thin line as a system title bar.
- Rejected: one fixed height, because the medium height keeps the page in view.
- Rejected: an own fade mask under the address, because it matched no other screen and left a strip of another colour on iPad.
- Rejected: the soft style, because the rows showed through the capsule.

## Risks / Trade-offs

- Lowering a scrolled sheet moves its list back to the start. Without that, the list would stay scrolled and could not be scrolled back.
