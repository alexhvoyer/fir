# Proposal

## Why

Fir asks every time a page opens another app, so a link type the user trusts costs an extra tap each time (GitHub issue 7). The user wants Fir to remember the answer, with a place in Settings to change it. Asking stays the default: before 4 November 2026 Fir opened apps with no question, and that was closed as a security hole.

## What Changes

- The question names the link type and offers Open Once, Always Open, Never Open and Cancel. Cancel and Open Once save nothing.
- The answer is saved per URL scheme: Always Open for `reddit` says nothing about any other app.
- Links to the App Store, app installs, Shortcuts and system settings never get Always Open.
- Private tabs keep today's question (Cancel, Open), save nothing and ignore saved answers.
- Call links (`tel`, `facetime`, `facetime-audio`) keep today's behaviour and are never remembered. `mailto` and `sms` can be remembered.
- An Always Open link opens without a question once per tap or per load the user starts. After that Fir asks again, so a page cannot throw the user out of Fir in a loop.
- A tapped link refused by Never Open shows a short capsule, so it does not look broken. A script's attempt is refused silently.
- Settings > Privacy & Security gets a page, Opening Other Apps, that lists the saved answers to change or delete.
- Links from userscripts follow the same rules, because the saved answer applies with or without a tap.

Out of scope: https links that iOS would open straight in an app, and an answer per site.

Cost, accepted by the owner: with Always Open for a scheme, any site can open that one app without a question.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `security-and-privacy`: "Other apps open only from the page, after asking" becomes a rule about the user's answer, with the limits on what can be remembered.
- `settings`: a page that lists and changes the saved answers.
- `action-feedback`: a capsule for a tapped link that Never Open refused.

## Impact

- `Fir/BrowserModel.swift`: the end of the navigation policy decision, and the record of the last tap.
- `Fir/PageDialog.swift`: a dialog with several answers; today it has one confirm button.
- A new `Fir/AppLinks.swift`: the saved answers and the rules for them.
- `Fir/PrivacySettingsView.swift`, `Fir/SettingsIndex.swift`, `Fir/ActionFeedback.swift`, `Fir/Localizable.xcstrings` (de, es, fr, it, pt-BR, ru).
- `FirTests` and `docs/regression-checklist.md`.
- No new dependencies. Answers stay on this iPhone and are not synced.
