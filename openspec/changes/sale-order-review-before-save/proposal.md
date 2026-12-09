## Why

The owner (2026-12-05, for the CS team): "When the CS team logs in they should be able to create a sale order
easily and verify it easily. Before saving they must be able to check that everything is correct. They like the
web because one window shows everything. The mobile app needs a better UI/UX."

On 2026-12-04 the app form got named tabs, a Back/Next bar and a "Check and save" bottom sheet (built without an
OpenSpec change; recorded here). What is still missing for CS:

- The check is a sheet that opens a whole tab, not the field: on a long tab (Address, Forwarding) the user hunts
  for the marked box.
- The web's **past-date block on new jobs** (ETA/ETB/ETD of a shown vessel, pickup, delivery before today) is only
  a warning in the app, so the app can save a job the web refuses.
- The bloc's own stops (no item line, a job type's must-fill box) only show as a toast after "Save job"; the
  check page does not show them.
- Items are shown only as a count; CS cannot see each line's quantity × rate, a line with no price, or the charges
  this customer usually pays (the web's **charges hint**, cc1 step 3).
- When editing, nothing shows what was changed.

## What Changes

- **Review before save page** (full screen, replaces the sheet). One page like the web's single window, grouped:
  Customer & job · Route & ports · Dates (all dates of the job in one list) · Cargo · Items & charges ·
  Forwarding · Addresses. A status banner on top (red: must fix / orange: please check / green: looks right).
  Every marked row has **Fix**: the page closes, the form opens the right tab, scrolls to that box and outlines it
  for a moment. **Save happens only from this page** (the form's bottom button is "Check and save"/"Check and
  create" as today).
- **Stops on the page** (red, "Fix first" instead of Save): customer, job type, job status, no item line, a
  must-fill box of the job type (new job), and a **past date on a new job** (the web's rule: by day, shown legs
  only, pickup and delivery; a saved job is never checked). The bloc also refuses a past date on a new job, with
  the web's message, as a second guard.
- **Warnings on the page** (orange, may save past): wrong order (ETD before ETA, delivery before pickup, warehouse
  out before in), a year typo (> 1 year ahead), a vessel with no port/ETA, an item line with rate or quantity 0
  (the web's "no price yet", rule 5), and **Usually also charged**: the shared `POST /api/charges-check/hint` the
  web's sale order calls, shown when the page opens; it never blocks and a failure only hides the box.
- **Job number**: a new job shows "Given by the server when saved" (job-number-from-server), not the preview number.
- **Changed marks when editing**: a row whose value differs from the job as it was opened shows "Changed" and the
  old value.
- **Quick entry path on the form**: a "To save" strip at the top of the Job tab (Customer · Job type · Status ·
  Items) with a tick or a tap that jumps to the box; tab dots are red for a stop and orange for a warning; the Next
  button names the next tab.
- **Form quick fixes (owner 2026-12-05, chose "keep tabs, quick fixes" over a one-page form):** a filled box keeps
  its name above the value; one thin header (job no + date, total, bill type) replaces the two top cards; a new job
  shows "No. given on save" instead of the preview number; on the Job tab the order is Customer → End customer →
  Job type → Job status → sea freight card, then **Items & charges** (titled, with a count), then Remarks / DO
  description; the tab strip uses short names (Job · Cargo · Loading · Off vessel · Address · FW) so they fit, and a vessel tab
  the job type does not use is hidden; the sea freight "Add container" note no longer overflows.
- **Every box always shown (owner 2026-12-05):** a "More fields" fold was tried and taken out; all boxes of a shown
  tab stay visible.
- **Tab bar redesign (owner 2026-12-05, "better and good look, UX is very important"):** icon over name, equal-width
  tabs that fit without scrolling, a pill behind the open tab, and a badge per tab (green tick / red / orange).
- **Pickers over the form (owner 2026-12-05):** customer, job type and job status open a search sheet over the form
  instead of another page (recent customers, current choice ticked, status steps).
- **Items like the web (owner 2026-12-05):** Add item opens a product search, then an item card with the sale rate
  filled, the customer's quoted / usual rates as one-tap chips (shared `/api/charges-check/rates`), quantity −/+ and
  a live amount; lines are cards, tap to change, remove with Undo. The old number-pad dialog is gone.
- **One tap and an easy list (owner 2026-12-05):** "New sale order" and "Sale orders" on the CS home; on a phone the
  job list is a card per job with a search and a big "New sale order" button; tablets keep the table.
- **Simple filter (owner 2026-12-05):** one-tap date chips, plain "Dates are" and My jobs / Everyone, pickers in
  sheets, Reset / Show jobs, and the filters in use as removable chips on the list.

No backend change: the app calls the same Java endpoints as React (`/api/sale-orders/*`, `/api/charges-check/hint`)
and reads their answers as they are.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `sales-enquiries`: the sale order form's review-before-save page, its stops and warnings, and the quick entry strip.

## Impact

- App only: `lib/features/transaction/salesorder/add/` (review rules, review page, form tab anchors, bloc guard),
  `lib/core/charges_check/charges_hint_api.dart` (new), `auth_injection.dart`; tests under `test/features/transaction/`.
- No database, no backend, no SQL. Contact way, handled by and the address book picker are not part of this change
  (see design: follow-ups).
