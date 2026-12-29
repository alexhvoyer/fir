# Tasks

## 1. Keep the history

- [x] 1.1 Save and restore each regular tab's Back and Forward in the session file. Verify: a UI test that goes back after a relaunch and fails without the change.
- [x] 1.2 Load a restored page afresh, and keep a tab with a sent form off the disk. Verify: unit tests over a local server that fail without the rules.
- [x] 1.3 Drop the saved history with Clear History and Remember History off; never save it for private tabs. Verify: unit tests.

## 2. Check

- [x] 2.1 Update `docs/regression-checklist.md`.
- [x] 2.2 Run /code-review and `fir-security-reviewer` on the change.
- [ ] 2.3 On the phone: leave a tab with a few searches overnight, then go back. Not done: only the owner can. On the simulator two searches in one tab survived a relaunch (2026-12-29).
