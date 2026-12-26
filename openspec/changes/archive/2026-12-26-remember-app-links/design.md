# Design

## Context

See proposal.md for the motivation. Today the navigation policy decision ends with a fixed order: cancel add-on and Fir schemes, cancel anything not from the main frame, skip the dialog for a tapped call link, ask, then open. `PageDialog.present` returns a string or nil and has one confirm button. `mayShowDialog` allows five dialogs per page commit and only in a tab the user can see.

## Goals / Non-Goals

**Goals:**
- The saved answer sits after every existing refusal, so it can only skip the question.
- The rules are a pure function, so they are unit tested without a web view.

**Non-Goals:**
- No sync of answers between devices, no import, no per-site answers.
- No change to how WebKit treats https links that belong to an app.

## Decisions

**One type holds answers and rules.** `AppLinks` in its own file, an observable shared object that keeps `[scheme: answer]` in UserDefaults, the way `SiteSettings` keeps its entries. A pure function takes the scheme, whether the tab is private, whether a tap just happened, whether the one unasked open is used up, and the saved answer; it returns open, refuse, or ask with a set of choices. The list of always-ask schemes lives there, and both the dialog and Settings read it. Alternative: branches inside the policy decision. Rejected, because that function is long already and cannot be tested.

**An entry that is not allowed is not honoured.** The function checks the always-ask list before the saved answer, so a scheme added to the list later stops opening at once even if an older build saved it.

**Several buttons in the system alert.** `PageDialog` gets a second entry point that takes the choices and returns the one picked; the present-once and removed-by-iOS handling is shared with the current one. The alert stays a `UIAlertController`: with four actions iOS stacks them by itself. Order: Open Once (preferred), Always Open, Never Open, Cancel. Alternative: Cancel and Open with a "Remember" switch. Rejected, because a system alert has no switch and it would need custom drawing.

**The scheme is shown as page-supplied text.** A scheme holds only ASCII letters, digits, `+`, `-` and `.`, so it cannot carry spoofing characters, but it can be long. It is lowercased and cut to 30 characters in the dialog and in Settings; the full scheme is what is saved.

**One unasked open per user step.** The tab keeps a flag set by an unasked open and cleared by the existing tap recogniser and by loads and reloads started from Fir. It is not cleared on commit, since a page can commit by itself. A new window or a tab an add-on opens takes the flag over from the tab in front, and a page that arrives from another app starts with it set, or a round trip through that app would loop. While it is set, the function returns ask.

**Save after opening.** `UIApplication.open` reports whether an app took the link; Always Open is stored only on true. Never Open is stored at once.

## Risks / Trade-offs

- [With Always Open any site can open that app with any link it accepts] -> accepted by the owner; the scheme is named in the question, risky schemes are excluded, Settings can undo it.
- [An app not on the excluded list does something at once when its link opens] -> cannot be known in advance; the list can grow and applies to saved answers.
- [Alerts from an app link and from a page compete] -> they share the limit of five per page.
- [A tap elsewhere on a looping page allows one more open] -> the next one asks again, and Never Open ends it.
- [A tapped https link whose site belongs to an installed app opens that app with no question: WebKit hands it to iOS] -> seen with Maps on the simulator and on the phone; kept, as iOS users expect it (owner, 2026-12-26). By the code a private tab does the same; not checked.
