# Design

## Context

`WKWebView.interactionState` is a `Data` with the back-forward list and each page's scroll position. Fir already puts it back into a tab unloaded by the user, from memory. A probe on the simulator restored it in a new process: five pages took about 2 KB, and reading it took under 0.1 ms.

## Decisions

- **In the session file, per tab.** It is written, replaced and dropped together with the tab's address, so a closed tab leaves nothing behind and the two cannot disagree. Rejected: a file per tab, which needs its own cleanup.
- **A tab not opened since launch hands its saved history on** to the next save unread, without making a web view.
- **The address wins.** If the saved history cannot be read (say, after an iOS update) or its current page is not the tab's address, the address loads.
- **A size limit per tab**, 256 KB. Pages can put data of their own into history entries, and the file is written on every save.
- **Clearing History marks open tabs** as not to be saved until the next launch, because WebKit has no public call to empty a list. Their Back keeps working until then, as before. Deleting one page does so for the tabs that hold it. Turning Remember History off and signing out do the same for all tabs, and tabs that open a page while it is off are marked too.
- **A sent form marks its tab too.** A probe found the whole form in the data, a typed password included. Text typed but not sent was not there, also after leaving the page. A form answered with a redirect, as most sign-ins are, is not in the list, so those tabs are saved. A form sent in a frame counts as soon as it is sent, since a frame's commit is not reported. Rejected: cutting the form out of the data, whose format is private.
- **The restored page reloads once it has committed.** WebKit restores from its cache however old the copy is, and a reload asked for earlier is ignored. Loading the address instead would add an entry and lose Forward. The cost is a second request when the page was not in the cache.

## Risks

- WebKit's format is private and may change. The fallback is the address alone, which is what Fir did before.
