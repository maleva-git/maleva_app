## 1. Rules (pure Dart)
- [x] 1.1 `past_dates.dart`: the web's past-date rule for a new job (shown legs, pickup, delivery, by day)
- [x] 1.2 `vessel_time_must.dart`: `missingMustFillAll` (every missing box with its field id); `missingMustFill` keeps returning the first
- [x] 1.3 `save_review.dart`: grouped sections (Customer & job, Route & ports, Dates, Cargo, Items & charges, Forwarding, Addresses), field id per row, `blocks` flag, stops (customer, job type, status, no item, must-fill, past date), warnings (order, year, vessel port/ETA, no price), server job no, changed marks
- [x] 1.4 Bloc save refuses a past date on a new job (second guard, web message); optional `clock` for tests (two older bloc tests pinned to 2026-10-01)

## 2. Charges hint
- [x] 2.1 `lib/core/charges_check/charges_hint_api.dart`: `POST /api/charges-check/hint`, request like the web's `hintRequestOf`, Java `Hint` read as sent; registered in `auth_injection.dart`

## 3. Screens
- [x] 3.1 `sale_order_review_page.dart`: full page, banner, sections, Fix per marked row, Usually also charged, Keep editing / Save job / Fix first
- [x] 3.2 Form: field anchors + jump-and-outline; "To save" strip on the Job tab; red/orange tab dots; Next names the next tab; keeps the first loaded state of a saved job
- [x] 3.3 Remove the old bottom sheet

## 3b. Form quick fixes (owner 2026-12-05)
- [x] 3b.1 Label above a filled search box; floating labels on text boxes and address boxes
- [x] 3b.2 Thin job header (job no / "No. given on save" + date, total + invoice, bill type); old two cards removed
- [x] 3b.3 Job tab order: customer → end customer → job type → status → sea freight; items (titled) before remarks / DO
- [x] 3b.4 Short tab names (Job · Cargo · Loading · Off vessel · Address · FW); Next keeps the full names
- [x] 3b.5 Sea freight "Add container" note wraps instead of overflowing; long job no shrinks to fit
- [x] 3b.6 Vessel tabs the job type does not use are hidden (not grey); tab controller follows the job type, Back/Next/Fix use the shown tabs
- [x] 3b.7 ~~"More fields" fold~~ built and taken out the same day: the owner wants every box always shown (2026-12-05)
- [x] 3b.8 New tab bar (`sale_order_tab_bar.dart`): icon over name, equal-width tabs (no scrolling), pill behind the open tab, badge per tab (green tick filled, red stop, orange check); screenshot test `test/visual/sale_order_tabs_test.dart` (overflow check always, PNGs with SHOTS=1)
- [x] 3b.9 Customer, job type and job status picked in a sheet over the form (`pick_sheet.dart`), not another page: search (words in any order; keyboard opens for customers), recent customers first, current choice ticked, status steps (tick / number, Now / Next step); lists from the same shared Java lookups, a failed reload keeps the known list; test `pick_sheet_test.dart`
- [x] 3b.10 Items like the web (owner 2026-12-05): "Add item" → product search sheet (name or code) → item card with the product's sale rate filled, the customer's quoted / usual rates as tap chips (shared `POST /api/charges-check/rates`, read as sent; a failure hides them), quantity −/+, GST %, live amount (qty × rate + GST %), Add item / Add & next / Change product / Remove; lines shown as cards (tap to change, bin to remove with Undo); old number-pad dialog removed; bloc `SaveProductLine` (same pricing and fields as the old Add) and `RestoreProduct`; charges hint now sends the real item ids (`productIds`); test `sale_order_items_test.dart`
- [x] 3b.11 Rate log as the web (owner 2026-12-05): the rates shown on the item card and the chip tapped (1-3 suggestion, 4 quoted; an earlier tap is kept) are kept per charge and sent once after a successful save to `POST /api/charges-check/rates/log` (not awaited; a failure is only logged); receipt-only or empty suggestions are not logged
- [x] 3b.12 One tap to a new job (owner 2026-12-05): "New sale order" + "Sale orders" buttons at the top of the CS (Sales) home; the Sales Order list has a big "New sale order" button (filter button kept above it)
- [x] 3b.13 Sales Order list on a phone: a card per job (job no, status chip, customer / end customer, vessel + ETA, pickup, port, handler, DO / invoice, tap opens) with a search over the loaded jobs and a count, instead of the 15-column table; tablets keep the table; same colour rule; test `sale_order_list_test.dart`
- [x] 3b.14 Simple filter (owner 2026-12-05, `sale_order_filter.dart`): date chips (Today / This week Mon-Sun / This month / Last month / Pick dates), "Dates are" Job date / ETA (Both / Off / Loading) / Pickup, My jobs / Everyone, Handled by, Typed by (Everyone only), Customer and Status in search sheets, Clearance All / With / Without, job no and vessels, Reset + Show jobs; same search fields as before; active filters as chips on the phone list (x removes one and reloads, dates open the filter); old filter sheet removed; test `sale_order_filter_test.dart`

## 4. Checks
- [x] 4.1 Tests: past dates, review sections/stops/warnings/changed, hint request + reading, review page widget (Fix returns the field, Save only without stops)
- [x] 4.2 `flutter analyze`: no new issue (project count 632 → 626); `test/features/transaction`, sale order, auth and dashboard tests pass
- [ ] 4.3 Device test by the owner (new job with a past date, Fix on each section, edit shows Changed, charges hint)
