## Why
Owner (2026-11-02, fw2 forwarding one flow): an FW job typed by hand is a K1 / K2 clearance with no RTI, so its agent has no
RTI stop card and could not give the release no in the app (C3 works only on RTI stops).

## What Changes
- Affected capability: `forwarding` (forwarding agent dashboard, Route activities tab). New behavior; the RTI stop card's
  "Release no" (C3) is unchanged.
- A "Clearance FW jobs (no RTI)" strip above the route stops lists the agent's own K1 / K2 clearance stops of hand-typed FW
  jobs for the tab's dates (shared Java `GET /api/forwarding-jobs/clearance-stops?from&to`), each with "released x of y" and
  a "Release no" button.
- The button opens the same Release no sheet, reading `GET /api/forwarding-jobs/stops/{id}/jobs` and saving with
  `PUT /api/forwarding-jobs/stops/{id}/release` (`{jobId, releaseNo}`); answers have the C3 `StopJob` shape.
- The strip hides itself when there are none, or when the API fails / FW Job Order is off.

## Scope / exclusions
No change to RTI stops, the morning alarm, or other tabs. No new mobile-only endpoint: the Java API is shared (owner rule
2026-10-02); the server limits an agent to his own stops (RouteStopAccess).

## Backend
maleva-backend openspec `fw2-forwarding-one-flow` (FwStopReleaseService, FwStopReleaseRepository). New Java, no .NET source.
