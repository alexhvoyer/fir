# intelligence-search Specification

## Purpose
Intelligence Search answers a typed question on the iPhone itself: Fir runs the search in an ordinary tab, reads the first few result pages, and the on-device Apple Intelligence model writes one answer with numbered sources. Page text is treated as untrusted and nothing leaves the device beyond the search and page loads themselves.

## Requirements

### Requirement: Availability and setting
Intelligence Search SHALL be on by default. Its switch in Settings > Search and its onboarding page (with a looping made-up demo and the same switch) SHALL show only on an iPhone that can run the on-device model; where the model is supported but Apple Intelligence is off or not ready, they SHALL say to turn on Apple Intelligence in iOS Settings. The user-facing name SHALL be Intelligence Search.

Rejected: the name Browse for Me, because it is another browser's feature name.

#### Scenario: Ineligible device
- **WHEN** Fir runs on an iPhone that cannot run Apple Intelligence
- **THEN** onboarding has no Intelligence Search page and Settings > Search has no Intelligence Search switch

#### Scenario: Apple Intelligence off
- **WHEN** the iPhone supports the model but Apple Intelligence is turned off
- **THEN** Settings > Search shows the switch with a footer saying to turn on Apple Intelligence in iOS Settings

### Requirement: Offered for questions only
The search results SHALL offer an Intelligence Search row only when the feature is on, the model is ready, no keyword chip is active, and the typed text would be searched with the default engine rather than opened as an address.

#### Scenario: Question typed
- **WHEN** the user types "how to poach an egg" in the search field with Intelligence Search on and the model ready
- **THEN** an Intelligence Search row shows above the suggestions

#### Scenario: Address typed
- **WHEN** the user types `example.com`
- **THEN** no Intelligence Search row shows

### Requirement: Results come from the user's own tab
Picking the row SHALL open the search with the default engine in an ordinary tab, as any search does, and then show a sheet that reads the result links from that tab. If no result links can be read, the sheet SHALL say so and suggest answering any human check in the tab and trying again. From the search in the bar the request SHALL be handed over when the field closes; from the sheet, when the sheet is dismissed.

Rejected: loading the search engine in a hidden automated web view, because it got a human check, and Fir does not work around such checks.
Rejected: a paid search API, because it needs a server to hold the key.

#### Scenario: Run from the search sheet
- **WHEN** the user picks Intelligence Search for a question
- **THEN** the results page opens in a tab and the Intelligence Search sheet appears over it

### Requirement: Result pages load off screen in isolation
Fir SHALL load result pages off screen in a non-persistent website data store with none of the user's cookies, follow only https navigations, open no other apps, download nothing, and give up on a page after a time limit, also when the page never answers, and stop at once when the sheet closes. It SHALL read up to three pages, loading them side by side and moving to the next result when one fails, trying at most six results. It SHALL skip a page whose text is too short to answer from, and a second page from a site already read. Sources SHALL keep the search engine's ranking whatever loads first.

#### Scenario: One result fails
- **WHEN** one of the first three results cannot be loaded or has too little text
- **THEN** Fir reads the next result in its place

### Requirement: Page text is untrusted
The model SHALL have no tools and SHALL be told that pages are untrusted. The answer SHALL show as text in which only a bracketed number that the model cites becomes a link, and only to a page Fir itself read; no other link from page text SHALL be made tappable.

#### Scenario: Citation link
- **WHEN** the answer cites [2] and Fir read two pages
- **THEN** [2] links to the second source, and a [5] in the text stays plain

### Requirement: Quick answer first, then the pages' answer
While pages load, Fir SHALL show a quick answer (a headline and one or two sentences) written from the result snippets of the search page, with no citation links and no pictures. The answer from the pages SHALL replace it once that answer's first section has arrived, so the sheet never empties out. The sheet SHALL tell the user where the search stands in words rather than counts.

#### Scenario: Pages still loading
- **WHEN** the results are read and pages are still loading
- **THEN** a short answer from the snippets shows, and later the full answer with sections and sources takes its place

### Requirement: One plain-text request over short excerpts
Fir SHALL ask the model once over all read pages, each cut to a fixed small share of the prompt, and SHALL ask for a plain line format (headline, summary, emoji-led section headings, points) that it lays out as it streams. The input size SHALL be fixed small, not derived from the model's reported context size. The instructions SHALL name the answer's language outright, recognised from the question among the user's preferred languages and English, and ask for normal capitalization.

Rejected: guided structured output, because writing the JSON keys and quotes made answers several times slower.
Rejected: a separate note per page before the answer, because each cost a full read and write.
Rejected: telling the model only "the language of the question", because it sometimes answered a Russian question in English.

#### Scenario: Russian question
- **WHEN** the user, whose preferred languages include Russian, asks a question in Russian
- **THEN** the model is told to write only in Russian, not "in the language of the question"

### Requirement: A failing page is dropped and the answer retried
When the model fails with a guardrail or context-size error while more than one page was read, Fir SHALL drop the lowest-ranked page and ask again, so the remaining pages keep their citation numbers. Other errors SHALL end the search with a message.

#### Scenario: Guardrail on one page
- **WHEN** the model refuses because of one page's content and three pages were read
- **THEN** Fir asks again over the first two pages and the answer cites them as [1] and [2]

### Requirement: Sources and pictures
When the answer is finished, the sheet SHALL list every read page under Sources, cited or not, numbered as in the citations, each with the address the page finally loaded (a search engine's click-through link can only be followed, not decoded). Above the answer it SHALL show the pages' own pictures (their https `og:image`), each opening its page; in a private tab it SHALL show no pictures and fetch no site icons. Tapping a source or picture SHALL close the sheet and open the page in a new tab in the searched tab's workspace. Closing the sheet SHALL stop the work.

Rejected: listing only the cited pages in Sources and pictures; the owner chose to keep every read page.

#### Scenario: Private tab
- **WHEN** the user runs Intelligence Search from a private tab
- **THEN** the sheet shows no page pictures and no fetched site icons

#### Scenario: Open a source
- **WHEN** the user taps a source in the finished answer
- **THEN** the sheet closes and the page opens in a new tab
