## Design
- `RtiApi`: `fwClearanceStops(from, to)` (dates as yyyy-MM-dd), `fwStopJobs(stopId)`, `saveFwStopRelease(stopId, jobId, no)`;
  model `FwClearanceStop.fromJava` reads the Java record as it is (`stopId`, `fwJobId`, `fwJobNo`, `day`, `place`,
  `activityType`, `agentName`, `jobs`, `released`).
- `ReleaseNoSheet` gets `fwJob` (default false): true reads / saves through the FW job endpoints; everything else is the same
  sheet (one release no per job, Save per row).
- `FwClearanceStrip` (StatefulWidget) under `MorningAlarmBanner` in `RtiRouteActivitiesTab`, keyed on the tab's from / to so
  a new date range reloads it; reloads after the sheet closes; quiet on errors.
- Server: release no written to the job leg of the stop's K form (else leg 1) via `SaleOrderFieldUpdateService.updateForwarding`
  — the same column and forwarding row as C3.
