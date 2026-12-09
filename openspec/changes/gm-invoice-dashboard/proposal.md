## Why
Owner (2026-11-20): the new GM role (2000) needs the customer invoice dashboard on the phone too. Shared Java API,
read as it answers: maleva-backend `openspec/changes/gm-invoice-dashboard/proposal.md`. No backend change for the app.

## What Changes
- Sign-in map: role 2000 → `/dashboard/gm` (was `/unauthorized`).
- `features/dashboard/gm_dashboard`: `GmInvoiceApi` (DI), models, `GmDashboardCubit`, `GmDashboardPage`:
  month ‹ ›, four tiles, 12-month bars (this year beside last year, RM / count, tap a month), top customers
  (month / year), Find invoices (invoice no, customer dropdown with search listing every invoiced customer (owner 2026-11-20), Month / Year / Dates / All dates / Clear,
  PDF button opens the invoice link in the browser, Show up to 500). App bar: bell + log out. 403 → GM-only notice.

## Checks
flutter analyze clean; tests `test/features/dashboard/gm_dashboard/*` and `test/features/auth/dashboard_routes_test.dart`.
Device test by the owner after the backend is deployed.

## Shared widget touched
`core/widgets/searchable_picker_field.dart`: the sheet's rows sit in a transparent Material, so their tap ripple
shows (Flutter's debug check failed on it). No change in what the picker does.

## Find invoices, new look (owner 2026-11-20)
Labelled fields (Invoice number, Customer, Dates); typing an invoice number shows "Searching all dates" and fades the
date chips (the server ignores From / To for an invoice number); date chips show which period is on (month, year,
All dates, picked dates); results header with count + RM total; invoice cards with date, customer (tap = all their
invoices), job no and a PDF button; Reset. "All dates" now sends from 2000-01-01, so it really means all dates
(empty dates with nothing chosen meant this month; same fix on the web).

## Customers section (owner 2026-11-24)
"Customers · who gives jobs, who stopped": four numbers (active in 90 days, new in 90 days, booking less, stopped),
tabs Big customers / Booking less / Stopped / One job only with counts and a line saying what each means, a row per
customer (jobs, normal vs now, trend, status, handled by). A click / tap lists the customer's invoices in Find
invoices. Reads `GET /api/gm-dashboard/customers` as it answers (backend change gm-invoice-dashboard).
