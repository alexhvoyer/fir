# Proposal

## Why

A tester asked for Violentmonkey, which they use on another browser to send links straight to apps. Its background died at startup in Fir because two Firefox behaviours were missing, while Tampermonkey already worked.

## What Changes

- Two more generic shims for Firefox add-on backgrounds: `permissions.contains` answers `false` for a permission WebKit doesn't know, as Firefox does, instead of throwing; and when `browser.webRequest` is missing, an inert stand-in with empty option lists keeps add-ons that read it at startup from crashing. The adaptation version is bumped so installed add-ons get the shims.
- WebKit has no `webRequest`, so add-ons that block or change requests (ClearURLs, Privacy Badger, parts of Violentmonkey) cannot do that part of their job. The install dialog now says so for any add-on that asks for `webRequestBlocking`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `add-ons`: new requirements for the request-blocking line in the install dialog and for the two startup stand-ins that let Violentmonkey run.

## Impact

`Fir/ExtensionShims.js`, `Fir/Extensions.swift` (adaptation version, install dialog), `Fir/Localizable.xcstrings` (one new string, six translations). Installed add-ons are re-adapted once after the update; Tampermonkey then opens its own "updated" page once.
