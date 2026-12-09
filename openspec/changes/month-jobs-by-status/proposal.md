## Why
Owner (2026-11-18): the month's jobs by status (WAITING FOR BILLING, ASSIGNED, AT WAREHOUSE…) with employee and
customer, on the CEO and Super Admin screens of the app too, "better design", fast. Web + backend: maleva-backend
change mjs1-month-jobs-by-status.

## What Changes
- `MonthJobsApi` on the shared `GET /api/dashboard/month-jobs/{comId}?type=&month=` (read as it is, no backend change).
- `MonthJobsCard` (phone-first): month switch, one colour bar of the statuses, status chips (tap = only that status),
  Employees / Customers / Jobs; a person or customer opens their jobs in a sheet; a job opens the Sales Order form.
  One request per month and filter, kept while the screen is open.
- Shown on the CEO Sale Orders tab (follows its All / With / Without invoice chips) and the Super Admin SO tab
  (follows its All / With / Without tabs), phone and tablet.

## Not changed
Who sees these tabs (role 100 only, change so-numbers-super-admin). Invoices tab.

## Date range (owner 2026-11-18)
Quick chips (Today, This week, This month, Last month, Last 30 days) + "Pick dates" (showDateRangePicker, at most a
year) + ‹ ›; the API is called with `from` / `to`. Each range is kept while the screen is open.
