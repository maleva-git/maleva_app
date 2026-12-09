## Decisions

- Reads the Java `ApiResponse` `Data1` answer as it is (rule 2).
- A speech-to-text plugin (speech_to_text) was not added: new plugins that apply the old Kotlin Gradle Plugin break the
  zero-warning build (app-android-build-setup). The phone keyboard's microphone gives the same result for Tamil.
  A native microphone button can come later through the app's own channel, if the owner wants it.
- Read aloud reuses `TtsSummarySpeaker`; a missing voice (e.g. Tamil not installed) says how to add it.
- The receive timeout is 90 s (the AI can take a few seconds; two AI calls per question).
