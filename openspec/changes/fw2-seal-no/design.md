## Design
- `RtiApi`: `stopSeal`, `saveStopSeal`, `checkStopSeal`; model `StopSeal.fromJava` (Java `StopSealRules.View`: `stopId`,
  `kind` SEAL / BREAK, `sealNo`, `matches`, `savedBy`, `savedAt`, `expected`); `isSealStop(activityType)`.
- `SealNoSheet` (bottom sheet like `ReleaseNoSheet`): SEAL → text field + Save; BREAK → "should be: …" + Matches /
  Different (Different shows a field for the seal no seen). Matches is disabled until a seal no was typed at the seal.
- The server upper-cases and trims the seal no; one answer per stop (a new answer replaces it).
