## Why
Owner 2026-11-02: a job can carry two or three K8 forms (forwarding legs 1-3 with the same FW code), and they all ride
the same truck. Every rule picked only "the first leg with that form", so the 2nd and 3rd K8 never got a release no,
seal by, break seal by or SMK, were not locked on the job, and a K clearance stop could be marked done with them empty.
The app card also offered Release no on seal / break seal stops and showed no jobs until a sheet was opened.

## What Changes
- Backend: `ForwardingLegs.legsFor` (every leg 1-3 of the form, else leg 1). The RTI stop and hand-typed FW clearance
  stop list one row per job leg; the release no save takes an optional `leg` (none = first, as before); "missing release"
  names the leg when a job has several. FW job fill (seal by / break seal by / SMK) and the job-screen lock cover every
  leg of the form. The FW job view returns `releases` (job, leg, form, release no).
- App: every seal / break seal / K stop card shows the jobs on the truck with each release no and a Release no button
  (owner 2026-11-02, after a seal-only RTI had nowhere to give it); the sheet has one box per job leg.
- COMPLETED waits for release nos at the K clearance stop, or at the break seal when the RTI has none (K8 legs only);
  new `GET /api/forwarding-flow/stops/{id}/release-check` tells the app.
- Web: FW job view page has a Release nos card (one row per job leg). The job's Forwarding tab locks every filled leg.
- No SQL, no switch: same tables and columns.

## Impact
Backend `StopReleaseService`, `FwStopReleaseService`, `ForwardingLegs`, `FwJobLegLocks`, `ForwardingJobService`,
`ForwardingJobRules`; app `rti_api.dart`, `release_no_sheet.dart`, `stop_jobs_block.dart`, `rti_route_activities_tab.dart`;
web `ReleaseNosCard`, `ForwardingJobViewPage`, `model/forwardingJob.ts`.
