# Proposal

## Why

Fir's Lock Screen and Control Center control is called New Tab and shows a bare plus, yet it always opens the search sheet, whatever the New Tab setting says. The owner finds the plus unclear, and wants search on its own control, because search is the shortcut that matters most.

## What Changes

- Add a **Search** control (magnifying glass) for Control Center, the Lock Screen and the Action Button. It always opens the search sheet for a new tab, in either New Tab style.
- Change the **New Tab** control so it opens a new tab the way the New Tab setting has it: the full start page in Start Page style, the search sheet in Search Sheet style. Its symbol becomes `plus.square.on.square`, the system's new-tab glyph, instead of a bare plus. The control keeps its kind, so controls already placed stay.
- The Home Screen quick action New Tab matches the control: same symbol, same style-following behaviour.
- New Private Tab control and quick action, and Command-T, are unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `system-integration`: adds the requirement for the Search, New Tab and New Private Tab controls, which no spec covers yet.
- `search-and-new-tab`: the "outside the bar" rule names its sources, so the New Tab control and quick action, which now follow the New Tab style, are not among them.

## Impact

- `FirWidget/Controls.swift`: new Search control, New Tab symbol.
- `Shared/NewTabIntents.swift`: a search intent beside the new-tab intents. The request type grows from private-or-not to three kinds.
- `Fir/FirApp.swift`, `Fir/BrowserModel.swift`, `Fir/BrowserView.swift`: the app turns the three kinds into search, new tab per style, or private search.
- `project.yml` and `Fir/Info.plist`: the New Tab quick action's symbol.
- Strings: "Search", "Open Search" and the control descriptions need translations in `FirWidget/Localizable.xcstrings` and `Fir/Localizable.xcstrings`.
- No change to private-tab handling or to external URL handling.
