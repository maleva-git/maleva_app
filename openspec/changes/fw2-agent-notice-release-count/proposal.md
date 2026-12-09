## Why
Owner 2026-11-02 ("fix 1 and 2"): (1) a hand-typed K1 / K2 clearance FW job (no RTI) told its agent nothing — he found
it only by opening RTI Activities on the right day; (2) the office saw missing release nos only inside each FW job.

## What Changes
- Backend `FwClearanceNotices`: when a hand-typed FW job is created or edited, each agent of a K clearance stop that is
  new for him (new stop, or place / activity / time changed) gets a bell + push (kind `FW_CLEARANCE_STOP`, title
  "FW2611-0005: clearance for you", one line per stop). Not for a cancelled FW job; only people with the forwarding agent
  job; after commit. Switch `forwarding-job.clearance-notice.enabled`, ON (env FW_CLEARANCE_NOTICE_ENABLED=false stops it).
- App: the notice opens RTI Activities (the "Clearance FW jobs (no RTI)" box is there).
- Backend FW jobs list: `releasesGiven` / `releasesTotal` per FW job (one per K form leg of each line, two queries for the
  whole list). Web: FW jobs list has a Release no column, "2 of 3" amber or "3 of 3 ✓" green.
- No SQL.
