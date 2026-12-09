## Why

Owner / CEO 2026-11-10: the CEO wants to ask Maleva in his own words, by typing or voice, in English, Malay or Tamil.
Shared Java API from `maleva-backend` change `ask-maleva` (`POST /api/ask-maleva`); the web page uses the same API.

## What Changes

- New screen **Ask Maleva**: starter questions, answer language (Auto / English / Malay / Tamil), chat turns with
  "I understood: …", the day, the words, the table (first 30 rows), choices when several customers match, the list of
  question types for an unknown question, **Read aloud** (the app's own `com.kassapos.maleva/tts` channel, voice by
  language: en-MY, ms-MY, ta-IN) and **Wrong**.
- Voice input: the keyboard's microphone (Gboard / iPhone keyboard dictation, which supports Tamil and Malay). No new
  plugin, so the zero-warning Android build is unchanged; no audio is sent to Maleva.
- CEO Quick Access: **Ask Maleva** first.

## Impact

`lib/features/ask_maleva/` (new), `lib/features/auth/auth_injection.dart` (one registration),
`lib/features/dashboard/ceo_dashboard/view/ceo_go_to.dart`; tests.
