# Design

**Every tab not in memory, not only unloaded ones.** The owner chose the wider rule: the moon marks any tab whose opening loads its page again. After a relaunch that is nearly every card, which is true: restored tabs make their web view on first use. Marking only tabs unloaded by an action was the alternative; it would hide that restored tabs reload too.

**An observed flag beside the web view.** `loadedWebView` stays out of observation, since many views read `webView`. A separate observed `holdsPage` follows it, set wherever the web view is made or dropped, so only the title rows depend on it.

**Placement.** The moon follows the title as the pin does, secondary and caption-sized, so it reads as a state of the tab, not a button. It shows in the deck card's title row and in the grid cell's title.
