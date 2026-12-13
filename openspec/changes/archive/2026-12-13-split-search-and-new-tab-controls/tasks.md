# Tasks

## 1. Request path

- [x] 1.1 In `Shared/NewTabIntents.swift`, change the request to a three-kind enum and add `SearchIntent` ("Open Search"). Verify both the app and the widget extension build.
- [x] 1.2 Add `newTab` to `BrowserModel.SearchRequest`, map the kinds in `FirApp`, and handle `.newTab` in `BrowserView.openSearch` through `startNewTab()`, falling back to the sheet while a search is open. Verify by building, and by checking that Command-T still opens the search sheet in Start Page style on the simulator.

## 2. Controls

- [x] 2.1 In `FirWidget/Controls.swift`, add the Search control, change New Tab's symbol and description, keep its kind, and register the Search control in `FirWidgets`. Verify that the control gallery on the clean simulator lists Search, New Tab and New Private Tab with their symbols.
- [x] 2.2 Add translations for the new strings (de, es, fr, it, pt-BR, ru) in both string catalogs. Verify that the string check finds no missing translations.

## 3. Behaviour checks

- [x] 3.1 On the clean simulator, run the intents through the app in both New Tab styles. Verify the spec scenarios: Search opens the sheet, New Tab opens the start page in Start Page style and the sheet in Search Sheet style, and a private tab in front gives a regular tab.
- [x] 3.2 Add the controls to `docs/regression-checklist.md`, with the Lock Screen check on a phone. Verify the checklist entry names both styles.
- [x] 3.3 Run `/code-review` on the diff and fix what it finds. Verify the review ends with no open important findings.

## 4. Home Screen quick action

- [x] 4.1 Map the New Tab quick action to the style-following request in `FirApp` and give it `plus.square.on.square` in `project.yml` and `Fir/Info.plist`. Verify on the clean simulator that the icon menu shows the new symbol and opens the start page in Start Page style.

## Workflow follow-up

- Check the controls on the phone's Lock Screen.
- Archive the change once it is committed, so the main specs pick up the deltas.
