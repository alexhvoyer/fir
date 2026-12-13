# Tasks

## 1. Model

- [x] 1.1 Add a count of the tabs Close All changes in a workspace (regular tabs plus opened folder tabs). Verify: it is 0 for a fresh Zen workspace with unopened folders, and matches the cards with pages after opening some.
- [x] 1.2 In `closeAll(in:)`, for a Zen workspace: close regular tabs with no blank placeholder, unload opened folder tabs to unopened cards, select the last non-private tab outside the workspace (or a new blank one among this iPhone's own tabs), and keep `space` on the cleared workspace. This iPhone's own tabs and Private keep today's path. Verify: on the simulator, the deck shows the pinned list and no folder tab is loaded.

## 2. Page menu

- [x] 2.1 Use the new count in the tabs-button menu's Close All label and its `> 1` rule. Verify: the label leaves out unopened folder tabs.
- [x] 2.2 From a page in a Zen workspace, close the page onto its card first, then run the clear with the deck showing. Verify with a recording (animation-check): the page lands on its card, then the cards leave, with no blank or fallback-card frame.

## 3. Deck menu

- [x] 3.1 Make the workspace title in the deck header a native `Menu` with a chevron, holding Close All N Tabs, shown only when the count is above 0. Verify: the chevron shows on a workspace with tabs and disappears after the clear, on iPhone and on wide layouts (iPad, Duo).

## 4. Strings, checklist and checks

- [x] 4.1 Add translations for any new or changed strings in `Fir/Localizable.xcstrings` (de, es, fr, it, pt-BR, ru). Verify: the catalog has no stale or missing entries for them after `scripts/sync-strings.sh`.
- [x] 4.2 Add regression checks to `docs/regression-checklist.md`: clear from a page and from the deck, a workspace with folders, a pale essential afterwards, the deck not moving to another workspace, and this iPhone's own tabs still leaving a blank tab. Verify: run them on the simulator in the Fir Test workspace.
- [x] 4.3 Run `/code-review` on the change and fix its findings. Verify: no open important findings.

## Workflow follow-up

- Archive the change and sync the spec into `openspec/specs/workspaces-and-zen-sync/spec.md` in the same commit as the code.
