# Sale order: a new job needs its vessel ETA and ETB

Owner, 2026-12-03 (the same rule as the web sale order page, `saleOrder.validation.ts`).

## Why
Jobs were saved with an empty ETA or ETB on a vessel tab the job type shows, and the times were chased later.

## What changes
- A **new** job is not saved while an ETA or ETB box is empty that the job type shows (ticks on Master > JobType
  Fields: `L ETA`, `L ETB`, `O ETA`, `O ETB`) and the person may fill (the page's field permission for that box).
  Message: "Please enter Off Vessel ETA" (or ETB, or Loading Vessel).
- A saved job is never checked, so old jobs can still be updated.
- VESSEL TO VESSEL stays free (also when spelled "VESSEL-TO-VESSEL" or "V2V").
- AIR FREIGHT IMPORT and AIR FREIGHT EXPORT stay free too (owner, 2026-12-03; both "FREIGHT" and "FRIEGHT").
- FORWARDING AND HANDLING ("FORWADING  AND HANDLING" in the master) stays free too (owner, 2026-12-03).
- SEA FREIGHT IMPORT: the Off Vessel ETA and ETB are free; the Loading Vessel ones are still asked for (owner, 2026-12-03).
- App only: no API change. The Java API has no such rule; web and app each check before the save.

## Files
- `lib/features/transaction/salesorder/add/bloc/vessel_time_must.dart` (new)
- `lib/features/transaction/salesorder/add/bloc/salesorderadd_bloc.dart` (save handler)
- `test/features/transaction/sale_order_vessel_time_must_test.dart` (new)

> Superseded 2026-12-03 by change job-type-must-fill: the rule now follows the Must fill ticks, not job type names.
