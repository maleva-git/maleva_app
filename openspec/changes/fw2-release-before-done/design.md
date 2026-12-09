## Design
- `rti_api.dart`: `releaseNeededBeforeDone(activityType)` (K digit + "CLEARANCE") and `missingRelease(jobs)`, the same
  rules as the server.
- `RtiRouteActivitiesTab._complete`: COMPLETED goes through it; non-K stops dispatch `UpdateRtiStatus(id, 1)` as before.
- A server refusal still shows through the bloc's existing `RtiActivitiesActionFailure` snack bar.
