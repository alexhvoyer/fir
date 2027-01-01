## Why

On a phone recording the page menu's rows slid under the address capsule and showed through it, and a swipe up sometimes scrolled the list and sometimes raised the sheet. The owner then asked for one look wherever content goes under a header in Fir's menus, as Apple's guidelines and iOS Settings have it.

## What Changes

- The page sheet's list scrolls only where the sheet cannot grow further. Lower down, every swipe up raises the sheet.
- Lowering the sheet puts its list back at the start.
- The page menu's address, the search sheet's field and the search panel's field become safe area bars with the system's automatic scroll edge effect, as every titled screen has.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `address-bar-and-page-sheet`: when the page sheet's list scrolls.
- `appearance`: one scroll edge effect under every menu header.

## Impact

`Fir/PageSheet.swift`, `Fir/NewTabView.swift`, `FirUITests/SmokeTests.swift`, the regression checklist.
