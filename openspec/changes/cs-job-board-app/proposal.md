## Why

Owner 2026-11-18 (design/cs-board-v2.md): the CS team should stop using the shared Excel; the web CS Job Board (v1 +
v2 "nothing fixed") is built on the shared Java `/api/cs-board`. The phone needs the same board so the team can check
and update jobs away from the desk. No .NET source: the board is a Java-first feature; the app reads the Java answer as
it is and no endpoint is added or reshaped for the app.

## What Changes

- New screen **Job Board** (`lib/features/cs_job_board/`): person tabs (My jobs, each teammate, My team for a leader,
  Everyone, saved views when v2 is ready, "+ Save view"), search, Group by (section, vessel date, collection date,
  vessel, customer, job type, port, my group, none), filter sheet (vessel day, customer, job type, port, follow-ups
  due), lane chips with counts, folding coloured sections, compact cards, the to-do lines on My jobs, a "New enquiry"
  sheet, pull to refresh.
- **Job detail** page: every board field edited in place (`PATCH /{id}/fields` or `/enquiries/{id}/fields`; customer,
  job type, owner and truck from pickers), next step + follow-up date, group, extra fields by type
  (`PUT /{kind}/{id}/extra`), the quick actions without "Billed", a note, the colour mark, the vessel legs (read only),
  the history, "Became a job" / "Cancel enquiry", and Open sale order (the app's sale order screen).
- v2 parts hidden while `v2Ready` is false; a 403 on a write shows "View only"; a 409 shows the server's message; a
  colleague's to-dos are shown only when the server answers them (403 hidden quietly).
- Entry: **Job Board** button on the Sales (CS) and Admin dashboards' app bars, roles 100 / 200 / 300 (as the web route).
- Pure logic ported from the web `model/` (sections, grouping, follow-up due, filters, view config, actions) with unit tests.

## Not in this change

Managing extra fields ("Manage fields on the web"), the colour legend editor, adding / changing vessel legs, renaming a
saved view, the Excel import / export, the ZB tracker: they stay on the web.

## Impact

`lib/features/cs_job_board/` (new), `lib/features/auth/auth_injection.dart` (registers `CsBoardApi`),
`lib/features/dashboard/sales_dashboard/view/salesdashboard_dashboard_ui.dart`,
`lib/features/dashboard/admin_dashboard/view/admin_dashboard_ui.dart`; tests in `test/features/cs_job_board/`.
No backend or web change.
