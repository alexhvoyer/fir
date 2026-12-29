# Design

## Context

See proposal.md. A probe on the simulator asked iOS to open web links with `universalLinksOnly`. Sites with no app answered no in 0.2 to 3.5 ms, the first call in 72 ms; Maps answered yes and opened. The phone was not measured.

## Decisions

- **iOS is asked by opening.** `UIApplication.open` with `universalLinksOnly` opens the app or answers no and does nothing. Rejected: a built-in list of sites and `canOpenURL`, which allows 50 schemes and misses most sites. Rejected: asking on every link, because most sites have no app.
- **Fir decides, not WebKit.** Every web navigation is allowed with the policy value that tells WebKit not to try apps (allow + 2). It is not in the public headers; another shipping browser relies on it. If it stops working, links open apps as they did before.
- **Only a tapped link counts**, and what it redirects to until a page commits, so short links still reach their app. A script with no tap, a form, Back and Reload stay in Fir. A link from a subframe stays in Fir, as the rule for schemes has it.
- **Same site, no question.** iOS does not leave a site for its own app on that site's links, and neither does Fir.
- **The key is the host without `www.`, `m.` or `mobile.`** Rejected: the registrable domain, because `maps.apple.com` and `music.apple.com` are different apps.
- **Always and Never cover web links only.** `reddit.com` and `reddit` are two answers: a web link has a page to show in Fir, a scheme has none.
- **Open in Fir takes the place of Cancel**, so a page can be read here once without an answer being saved.
- **An app that no longer takes a link** means the page loads in Fir. With no saved answer the site is forgotten, so an app deleted later causes no more questions.
- **The note that a site has an app tells that it was visited**, so it goes when History is cleared, with a deleted page of that site, on sign-out and with website data. While Remember History is off it is kept in memory only.

## Risks

- One app may take only part of a site. Fir then asks on the other pages of that site too, once: an open that iOS refuses forgets the site.
