# Design

## Context

The widget is one `widgetURL`. `SearchIntent` and `NewPrivateTabIntent` already exist for the controls and reach the app through `NewTabRequest`. Fir has no speech code: its microphone and speech purpose texts serve websites.

## Goals / Non-Goals

**Goals:** three buttons on the small and medium widgets; voice search that needs no tap inside the app.

**Non-Goals:** a microphone button in Fir's own search field or address bar, a voice control for Control Center, spoken answers, voice search in private tabs.

## Decisions

- **Layout.** Search stays the wide capsule; New Private Tab and Voice Search are round buttons, below it on the small widget and beside it on the medium one. Three equal buttons were rejected: search is the most used and would lose its size.
- **Buttons are `Button(intent:)`** with the intents the controls use, plus one for voice. `Link` does not work on the small widget. `widgetURL` stays for taps beside the buttons.
- **Fir listens itself.** iOS gives an app no way to start the keyboard's dictation. `SpeechAnalyzer` with `DictationTranscriber` (iOS 26) runs on the device. `SFSpeechRecognizer` was rejected: it may send audio to Apple.
- **The pause opens the search**, as voice search does elsewhere. Waiting for Go was rejected: it needs a tap after a hands-free start.
- **The microphone is asked for before the search opens.** The system prompt makes Fir inactive, and with Lock Fir on the lock window then drops the keyboard, which closes the search panel.
- **The keyboard stays up while listening.** The search panel closes when the field loses focus, and typing over the words is the quickest way to correct them.
- **Results are joined by their time range.** `DictationTranscriber` sent whole phrases again with `isFinal` false to the end, so counting on final results lost or doubled words.
- **One route in.** Voice is one more `SearchRequest`, taken where the others are, so What's New and Lock Fir hold it back the same way.

## Risks / Trade-offs

- A language's model may not be on the device: the first use may need a download. The field says it is getting ready, and typing or Stop calls it off.
- The simulator never gets the language model: the voice part has to be checked on a phone.
- The small widget is tight in long languages: the capsule keeps one line, the round buttons have accessibility labels only.
