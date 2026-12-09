## Why
Owner 2026-11-02: an agent who did not give release nos on the day is asked by the office days later to "complete this
week's release nos". He needs one place that shows, per FW job number, the jobs still without a release no, and lets him
type them there.

## What Changes
- Backend (shared API, migrated from nothing — new on the fw1/fw2 FW job tables): `GET /api/forwarding-jobs/release-nos?from&to&pending`
  (`forwardingjob/release`: rules, repository, service, controller). One card per live FW job where the caller has a
  stop: the stop where release nos are given (K clearance, else break seal, else seal; an RTI FW job through its RTI stop
  link, a hand-typed one through its K clearance stop), and the job legs read exactly as the stop card reads them
  (`StopReleaseService.jobs` / `FwStopReleaseService.jobs`), so a save lands in the same place. pending=true: still to give;
  false: all given. Company scoped; an agent sees only his own stops, office roles every agent's (`RouteStopAccess`);
  range at most 93 days (default last 30 days to next 7). Read only.
- App: "Release no" tab after RTI Activities (forwarding agent dashboard; boarding dashboard with the forwarding agent
  job), and a side-menu entry + `/release_nos` page for other roles with that job. Header "N to give", Pending / Given,
  from-to dates; one card per FW job (FW no, truck, day, stop, "1 of 3"); one row per job (and per K8 leg) with the
  release no or a box + Save. Save uses the existing release saves (RTI stop or FW job stop) with the leg.
- No SQL.
