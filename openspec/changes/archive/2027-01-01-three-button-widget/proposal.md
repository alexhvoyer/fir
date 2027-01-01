# Proposal

## Why

The Home Screen widget is one button: wherever it is tapped, it opens search. The owner asked for three: "not only search but also a private tab, and voice search for example".

## What Changes

- The small and medium widgets get three buttons: Search, New Private Tab and Voice Search. The Lock Screen circle stays a single Search button.
- Voice Search is new in Fir: the search sheet opens listening, the words appear in the field as they are spoken, and the search opens after a pause.
- Speech is recognized on the device only.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `system-integration`: what the Home Screen widget shows and opens.
- `search-and-new-tab`: search by voice.
- `security-and-privacy`: when Fir itself may use the microphone.

## Impact

- `FirWidget/SearchWidget.swift`, `Shared/NewTabIntents.swift`, `Fir/FirApp.swift`, `Fir/BrowserModel.swift`, `Fir/BrowserView.swift`, `Fir/NewTabView.swift`, and a new file for listening.
- The microphone purpose text in `project.yml`, which today names websites only.
- New strings in the seven languages of the app and the widget. No new dependency: Apple's Speech framework.
