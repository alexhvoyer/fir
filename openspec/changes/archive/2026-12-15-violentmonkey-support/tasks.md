# Tasks

## 1. Shims

- [x] 1.1 Wrap `permissions.contains` so WebKit's "not a valid permission" throw becomes a `false` answer
- [x] 1.2 Add an inert `browser.webRequest` with empty `On*Options` lists when WebKit has none
- [x] 1.3 Bump the adaptation version so installed add-ons get the shims

## 2. Install dialog

- [x] 2.1 Add the request-blocking line when the manifest asks for `webRequestBlocking`, with translations

## 3. Check

- [x] 3.1 Simulator: Violentmonkey installs a script that runs; with Violentmonkey off it does not
- [x] 3.2 Simulator: Tampermonkey still catches a `.user.js` link with its install sheet
- [x] 3.3 Simulator: ClearURLs' install dialog shows the line, Dark Reader's does not
