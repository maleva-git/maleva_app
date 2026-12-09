## Why
Owner (2026-11-02): the forwarding agent marks his stop COMPLETED in the app; on a K clearance stop (K1 / K2 / K3 / K8) he
must first give the release no of the job(s) — the customs release is the proof the clearance is done.

## What Changes
- Affected capability: `forwarding` (forwarding agent dashboard, Route activities tab, stop status dropdown).
- Choosing COMPLETED on a K clearance stop: the app reads the jobs of the stop (`GET /api/forwarding-flow/stops/{id}/jobs`);
  if any job has no release no it says so and opens the Release no sheet; only when none is missing does it send
  `PUT /api/rti-route-activities/{id}/status?status=1`. Otherwise it shows "Not done yet: no release no for …".
- The server refuses status 1 on such a stop while a release no is missing (shared Java API; the web path is the same rule).
- Seal, break-seal and other stops: unchanged. PENDING: unchanged.

## Backend
maleva-backend `StopReleaseService.requireReleaseBeforeDone`, called by `RTIRouteActivitiesController.status`.
