# Job type "Must fill" ticks (owner, 2026-12-03)

## Why
On 2026-12-03 the owner asked five times for a job type to be freed from, or held to, the port and ETA/ETB rules.
Each was a code change keyed on the job type's name. He wants to set it himself, like the Show ticks.

## What changes
- **Master > JobType Fields**: every ticked box that can be checked gets a second tick, "Must fill (new job)".
  Boxes that can be must-fill: L PORT, O PORT, LOAD VESSEL NAME, OFF VESSEL NAME, L/O ETA, ETB, ETD.
- Stored in the existing column `JobDetails.Mandatory` (unused until now). No new table or column.
- **Backend** `GET/PUT /api/job-type-fields/{jobTypeId}`: each field also returns `mandatory` and `canBeMandatory`;
  the save takes `mustFill` (names). `mustFill` left out = must-fill ticks untouched. A box that is not ticked to show,
  or cannot be must-fill, is never stored as must-fill. Super Admin only, as before.
- **Sale order (web and app)**: a NEW job is not saved while a must-fill box the job type shows is empty. Both read
  `mandatory` from the job type rows they already load (shared select-all-data); no new sale order API.
  A saved job is never checked (owner: new jobs only) — this now also holds for O Port / L Port on the web.
- The name-based rules of 2026-12-03 are removed (vessel to vessel, air freight, forwarding and handling, sea freight
  import). `isVesselToVesselLabel` stays on the web for the quotation load only.
- App: a box the person's field permission does not let them fill is not asked for.
- SQL `maleva-backend/src/main/resources/db/job-type-must-fill-01.sql` sets the starting ticks to the rules as they
  were, keeps a backup of the old `Mandatory` values, and prints a check list. Run it BEFORE the deploy.

## Not done
- No red star on must-fill boxes on the sale order yet; the message at Save names the box.
- No server-side check on the sale order save (the web and app check, as for the other save rules).
- Not migrated from .NET: legacy never read `JobDetails.Mandatory` for these boxes.

## Change 2026-12-05 (owner)
- A must-fill **port** (O PORT, L PORT) is also checked when a saved job is updated, on web and app: without it the
  job cannot be updated. The other must-fill boxes stay for new jobs only.
- Later the same day (owner): **every** must-fill box is checked on update too, not only the ports. New job and
  update follow the same ticks. The past-date check stays for new jobs only.
