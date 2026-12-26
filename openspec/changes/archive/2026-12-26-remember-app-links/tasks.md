# Tasks

## 1. Rules and storage

- [x] 1.1 Add `Fir/AppLinks.swift` with the saved answers and the pure decision function, including the always-ask list, call links, private tabs and the one unasked open. Verify: `FirTests` cover each requirement's rule and pass.

## 2. Asking and opening

- [x] 2.1 Give `PageDialog` a form with several choices that shares the answer-once handling. Verify: on the simulator, each button, a removed alert and today's dialogs answer correctly.
- [x] 2.2 Use the decision in the navigation policy after the existing refusals; save Always Open only after an app opened; set and clear the unasked-open flag. Verify: a local test page with a tapped link, a timer loop, a self-reloading loop and a subframe, in a regular and a private tab.
- [x] 2.3 Add the "App Link Blocked" capsule for tapped links. Verify: shows for a tap, not for a script.

## 3. Settings

- [x] 3.1 Add the Opening Other Apps page under Privacy & Security, with the picker, delete and empty state, and its entry in `SettingsIndex`. Verify: change and delete take effect on an open page; edge swipe goes back; `SettingsIndexTests` pass.
- [x] 3.2 Translate the new strings into de, es, fr, it, pt-BR and ru. Verify: `./scripts/check-strings.sh` passes; the dialog fits in German at the largest text size.

## 4. Check

- [x] 4.1 Userscript test: a script in Violentmonkey that redirects to an app scheme, with no answer, Always Open and Never Open, and one that opens it in a new tab. Verify: behaves as the spec says; findings recorded in the checklist.
- [ ] 4.2 On the phone: a real app's scheme with Always Open, `mailto`, a tapped call link, an App Store link, and an `apps.apple.com` page. Verify: as in the spec; the last one only reported. Partly done 2026-12-26: the owner tried app links on the phone; `mailto`, a call link and the App Store were not confirmed one by one.
- [x] 4.3 Update `docs/regression-checklist.md`. Verify: a case for each new behaviour, with the area it needs (`sim` or `phone`).
- [x] 4.4 Run /code-review and `fir-security-reviewer` on the change. Verify: no open important findings.
