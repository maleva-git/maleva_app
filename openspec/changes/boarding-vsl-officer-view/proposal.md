## Why
Owner, 2026-11-19: the boarding officer works only from the VSL tab of the Boarding dashboard. It must be clear at a
glance, must not miss a single vessel or job, and must not mislead with wrong or confusing data. Changing a job's
status must be easy. The officer is already at the port, so the port schedule's changed times are NOT shown: only
the times on the job.

Today the tab is one big card per job (ten label rows, "Offload Details" / "Loading Details" boxes), sorted by port
name, with "Please refer to ... details" lines for vessel-to-vessel jobs. Status is a dropdown inside a long form.

## What Changes
App only, and only for a boarding user (role 500 / 600 or the boarding extra job, `WorkJobs.isBoarding`). Every
other dashboard that shows VSL keeps today's screen. No backend change, no SQL.

- Same data call as today (`POST /api/dashboard/vessel-planning/{comId}`, the officer's own ports from Employee Master,
  Today = 2025-02-01 to today as now, Tomorrow = tomorrow).
- Jobs listed under each vessel in vessel time order (the job's ETA, else ETB; undated vessels after; jobs with no
  vessel name last under "No vessel"). Vessels before today are under an "Earlier days, not done yet" line,
  folded at first with its vessel and job counts (a tap opens it, a search shows its matches); today's under "Today". Every job is listed.
- A vessel-to-vessel job is listed under the vessel(s) whose day is the day being viewed; when neither is, under the
  nearer one. Its row names the other vessel ("then loads on MSC ANNA 21-11 15:30" / "came off KOTA LAYANG 19-11").
  So an offload done last week does not show again as work for today.
- Port chips with job counts, a search box, and a summary: Jobs, Vessels, To do, Done.
- Each job row: job number, Loading / Offload, customer, package, status, and a Status button.
- Status sheet: the statuses the officer may pick as large buttons (same rule as today: offload 10 / 28, loading 7 / 5,
  an officer without the admin job cannot pick 28, 5, 29), the current one marked. One tap saves the status only:
  the job's dates are not sent (the server keeps them) and the boarding officers are sent as they are. An Undo bar
  sets the previous status back. The sheet also shows customer, times, package, agent (with Call), CS and remarks,
  and opens the existing full update form ("Times, officers").
- "Updated 10:42" under the summary, pull down to refresh.
- A failed load says "Could not load your jobs" with Retry, never "no jobs". A failed refresh keeps the last list
  with a note that it may be out of date. A refresh (pull, or after a status change) keeps the list in place.

## Not changed
The data call, the full update form, the allowed-status rule, the other dashboards' VSL screen.

## Source
Old screen `vesselreportview_tab.dart` (status rule at the edit sheet; update `SaleOrderApi.vesselUpdate`).

## Second round (owner, 2026-11-19): fast and only the day's work
- The list shows only the work of the day being viewed (Today or Tomorrow). Older open jobs are not shown to the
  officer (the "Earlier days" section is removed; the office still sees them on Cargo Clearance). Work with no date
  (or no vessel) on the job is kept at the end under "No date on the job: check with the office", so nothing is lost.
- A leg whose work is over is not shown: the loading (or a job with no vessel) in DELIVERY DONE, LOADING DONE or
  later; the offload also in UNLOADING DONE, which leaves a vessel-to-vessel job's loading to do.
- Every job row has two big buttons: Photo (camera or gallery, stored with the job's boarding photos as the old
  boarding screen does) and Job done / Offload done.
- Done is one tap: the leg's done status (offload 28 UNLOADING DONE, otherwise 5 DELIVERY DONE) saved alone (no
  dates, officers kept); the row leaves at once; Undo for 5 seconds. When the job has boarding photos, the
  "Boarding Status Updated" mail goes after the Undo time, as the old boarding screen sent it.
- Every boarding officer may set the done statuses (owner); the old rule kept 28, 5 and 29 for the boarding admin.
- Summary: To do, Done, Vessels. When the day's work is all done: "All done for today".

## Third round (owner, 2026-11-19): Pre Alert tab and a layout error
- Pre Alert tab, for a boarding user: the vessels coming to their own ports, Tomorrow (default), Next 3 days or Next 7
  days, day by day in the VSL design (vessels by time, jobs read only, tap for details). No Photo / Done (a look
  ahead). The old Pre Alert PDF form opens from a PDF chip. Same data call and own-ports lookup as the VSL tab. A
  failed load says so; no ports says "No ports set for you". Other users keep the PDF form as the tab.
- Fix: "Vertical viewport was given unbounded height" in debug after sign-in. The loading skeleton (a ListView) sat in
  a SliverToBoxAdapter; it and the empty / error boxes (which scroll inside) now sit in SliverFillRemaining. Same fix
  on the Cargo Clearance screen.

## Fourth round (owner, 2026-11-19): which jobs an officer sees, and a data fix
- Owner: an officer sees every job at their own ports, whether or not they are named on the job as a boarding
  officer. Checked: that is already how it works. The data call filters by the officer's ports (the job's loading
  port OR its off port) and by nothing else; the boarding officers on a job are only shown, never used to filter.
- Fix (found while checking): the data call lists a job once per vessel leg, and its OFF row carries the off vessel
  in `loadingVesselName` with an empty `offVesselName`. The app read each row as a job, so an offland job showed as a
  loading job (no date, Done set DELIVERY DONE instead of UNLOADING DONE) and a vessel-to-vessel job came twice.
  `boardingJobs` now joins a job's rows into one job with its real loading and off vessels (VSL and Pre Alert tabs).

## Fifth round (owner, 2026-11-19): the list was empty on the phone
- The empty screen now says why: "No ports set for you" (none in Employee Master), "No open job at your ports" (the
  server sent none), "No work for today" with how many open jobs are on other days and a See tomorrow button, or
  "All done". Under the summary: "Your ports: ..." (VSL and Pre Alert), so an empty list can be checked at a glance.
- The ports lookup is read directly (`EmployeeApi.portNames`) in the VSL bloc's boarding branch and the Pre Alert view:
  the old helper answered an empty list on any failure, which looked like "no ports, no jobs".
- A job matches only when its loading or off port is written exactly like a port of the officer (server rule, `SPort
  IN (...) OR OPort IN (...)`); a spelling difference between Port Master and the job hides the job. Not changed here.

## Sixth round (owner, 2026-11-19): "No ports set for you" for an officer who has ports
- Cause: `EmployeeApi.portNames` named the officer's assigned ports from `GET /api/port-masters`, which answers only
  the ports of company 0 (`PortMasterService.listAll`). The company's ports had no name there, so every assignment
  was dropped and the officer read as having no ports (the old VSL and Pre Alert screens had the same fault).
- Fix (app only, the backend answer is read as it is): the names come from `GET /api/port-masters/company/{id}`.

## Seventh round (owner, 2026-11-19): one button per vessel
- Each vessel is one button (time, name, ETB / ETD, job count); a tap shows its jobs, another tap hides them. A
  search, or a list with a single vessel, shows the jobs at once. Same on the Pre Alert tab.
- The day chips show the date ("Today · Thu 19 Nov"); Search is an icon at the right edge, always in reach.
