## Why
Owner (2026-11-16): "you add in web all feature, you add in mobile". The web got the CS job-handling work (backend
changes js1 status log, js2 cancel reason, js3 Handled by, js4 CS Workload; Fleet H1 job history). The app had none
of it: no job history, no cancel reason, no Handled by, no workload.

## What Changes
- New `JobHandlingApi` (`lib/core/sale_order/job_handling_api.dart`) on the SAME Java endpoints as the web, read as
  they are (no backend change): `GET /api/sale-orders/{id}/history`, `GET /api/sale-orders/cancel-reasons`,
  `GET|PUT /api/sale-orders/{id}/cancel-reason`, `GET|PUT /api/sale-orders/{id}/handled-by`,
  `GET /api/customers/handler-people`, `GET /api/sale-orders/workload`.
- Sales Order form (saved job): HISTORY button (status changes, other changes with who / when / screen, RTIs, "Add
  reason" for a cancelled job with none) and "Handled by NAME · source" under the title; a leader taps it to move the
  job (server decides `canChange`).
- After saving a job as cancelled (Sales Order form, JobStatus Update) with no reason yet: the cancel reason sheet
  (fixed reasons, note when needed, "Later" skips).
- Sales Order list: "Handled By" column after Status; "Handled By" filter (sends `HandledById`, as the web).
- CS Workload page (`/dashboard/customerservice/workload`, the web's path) in the side menu for roles 100/200/300:
  people with open / stuck counts, Stuck / All open / Waiting / No date, tap a job to open it, long-press for history.

## Impact
App only. Backend and web unchanged. Before `hb-01` is run the chip and column are empty and the page says so.

## .NET source
None: these are Java APIs written for js1-js4 (no .NET equivalent).
