## Why
Owner, 2026-11-19: the page "Vessel Planning" is now "Cargo Clearance", and the phone screen must be as easy to read
as the reworked web page. He approved a sample drawn after two research rounds (ERP list patterns: SAP Fiori object
cell and KPI header, ServiceNow cards, Dynamics sheets; schedule apps: Flighty, Google Maps transit, Jobber).

What is wrong with the screen today (`vesselplanningweb_tab.dart`):
- One big card per job with ten label rows; three or four jobs fill a phone.
- Jobs are in plan order only; nobody can see which vessel comes first or how many jobs a vessel has.
- An offland job's vessel times (`SOETA` ...) are not shown at all; a vessel-to-vessel job shows as a loading job.
- Update opens only by long-pressing a card, with a small hint text.
- The job's person in charge is sent by the server (`PICName`) and ignored.
- The app never asks which vessel times the port changed (`POST /api/vessel-changes/for-jobs`); the web does.
- The filter panel is open on top and pushes the jobs down.

## What Changes
App only. No backend change, no SQL: every value is already on the shared Java API the web uses.

- **Name:** the screen says Cargo Clearance (done 2026-11-18, `menu_label.dart`).
- **Top of the screen:** day buttons (Today, Tomorrow, 3 days, Week), three count tiles (Jobs, Vessels, ETA changed;
  the last one filters), and a chip row: Filter, All ports and one chip per port with its job count, By vessel / Plan
  order.
- **Filter:** the existing filter and plan fields (plan no and date, from / to, ETA type, onboard done, ports,
  employee, remarks, VIEW) move into a panel that opens from the Filter chip and is closed at first.
- **By vessel (default):** jobs listed under each vessel in vessel time order (ETA, else ETB; undated last; jobs with
  no vessel last). The vessel heading leads with its time and stays on top while its jobs scroll. Every job is
  listed; a vessel-to-vessel job is under both vessels and is still one job (one tick, one update, one saved row).
- **Plan order:** the flat list in the plan's order with the drag handle, as today's SORT mode.
- **Job row:** one shape for every job: tick, job number, customer, port and person in charge; on the right the work
  (Loading / Offload) and the status as a dot with its word. A vessel-to-vessel job shows its two vessels as two
  dots on one line.
- **ETA changed:** amber, never red. The vessel heading says the port's time, the job's time and the difference in
  words ("was 13:15 · 2h 15m later").
- **Now line:** when the searched days include today, a line marks where the current time falls between vessels. A
  vessel whose jobs are all done is dimmed.
- **Job sheet:** tapping a row opens a sheet with the change note, both vessels with their times, status, person in
  charge, package, boarding officers and remarks, and one Update button (needs the edit right). Update opens the
  existing "Sale Order Update" sheet. Long-press is no longer the only way in.
- **Save bar:** the count of ticked jobs and Save plan at the bottom.

## Not changed
- The search, save, delete, update and saved-plan calls and their payloads.
- The saved-plans sheet and the Sale Order Update sheet.
- Page rights (`PageView`, `PageAdd`, `PageEdit`, `PageDelete`).

## Not done
- "Use port time" in one tap (the sample showed it as optional). The change note tells the user the port's time;
  they type it in Update.
- Bulk update of several ticked jobs.
- The "Port says these days" list of jobs outside the plan (web only).

## Source
Web: `maleva-front-end/src/features/vessel-planning` (model/vesselGroups.ts, etaOrder.ts, rowPorts.ts, etaFlags.ts).
Backend: `VesselPlanningMasterService` (`PICName` = `SaleOrderMaster.EmployeeRefId`), `VesselChangeController` (`for-jobs`).
