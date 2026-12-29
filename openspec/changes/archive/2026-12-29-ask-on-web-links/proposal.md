# Proposal

## Why

The user who asked for saved answers (GitHub issue 7) tried them and wrote: "Universal Links still open external apps directly without displaying a confirmation prompt. I tried this with YouTube, Reddit, Amazon, and La Presse, and they all seem to bypass the permission system. Ideally, Universal Links would respect the same permissions as custom URL schemes."

A tapped `https` link was left to iOS, which opens the app at once. Asking first was rejected on 2026-12-26 because iOS does not tell ahead whether an app takes a link. It does tell when asked to open one, so Fir can learn which sites have an app here.

## What Changes

- A tapped web link to another site opens its app the first time, as now. Fir notes that the site has an app on this iPhone.
- From the next tap Fir asks: Open Once, Always Open, Never Open, or Open in Fir. The answer is kept per site, apart from the answers for schemes such as `reddit`.
- Sites without an app never cause a question.
- Private tabs open no app without a question and save nothing. A site not known to have an app opens in Fir.
- A web link tapped in a pinned tab or an essential follows the same rules. Until now it always opened in Fir, in a tab beside.
- Settings > Privacy & Security > Opening Other Apps lists websites next to link types.
- The note about a site goes with the history that shows it was visited. Saved answers stay until deleted, as those for schemes do.

Out of scope: naming the app in the question, which iOS does not tell; and addresses typed in the bar, bookmarks and history, which open in Fir as before.

Cost, accepted by the owner: the first link to each site opens its app without a question, and WebKit is told to leave links alone through a value it does not document.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `security-and-privacy`: web links with their own app follow the user's answer instead of being left to iOS.
- `settings`: the page of saved answers lists websites too.

## Impact

- `Fir/AppLinks.swift`, `Fir/BrowserModel.swift`, `Fir/PageDialog.swift`, `Fir/PrivacySettingsView.swift`.
- `Fir/Localizable.xcstrings` (de, es, fr, it, pt-BR, ru).
- `FirTests`, `FirUITests`, `docs/regression-checklist.md`, `CLAUDE.md`.
