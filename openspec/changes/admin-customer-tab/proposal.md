## Why

The owner wants the Customer Master on the phone (2026-11-06): on the admin dashboard, a Customer tab that shows
every customer with the same facts the web customer list now has (status, jobs, still to pay, last payment, days
to pay, black list), and a customer page with the job and payment boxes of Edit Customer.

## What Changes

- New **Customer** tab on the admin dashboard (Admin, Super Admin, CEO), before IR Report.
- The tab lists the company's customers from the shared Java `POST /api/customers/select` (the web list's API,
  rule 1). Search by name, code or account code; filter chips: All, Active, Sleeping, Lost, To pay, Black list.
  Each card: name, code, type, status chip, jobs this year / total, still to pay, days to pay, black-list mark.
- Tapping a customer opens a read-only customer page: status, Job details (`GET /api/customers/{id}/job-summary`),
  Payments (`GET /api/customers/{id}/payment-summary`), black list and reason, contacts and tax details from the
  list row. Phone and e-mail can be tapped to call or write.
- Read only: adding or editing a customer stays on the web for now.
- No backend change, no SQL: the three endpoints exist and answer as they are (rule 2).

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `master-data`: the admin dashboard gets a Customer tab and a customer page.

## Impact

- New `lib/features/customer_master/` (data, model, cubit, list tab, customer page).
- `lib/features/dashboard/admin_dashboard/view/admin_dashboard_ui.dart`: one tab added.
- Tests: tab order/length in `admin_overview_test.dart`, new customer master tests.
