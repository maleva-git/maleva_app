## 1. Check before coding

- [x] 1.1 Confirm the Java sale order save ignores unknown JSON fields (so an older backend still saves) - yes (no `fail-on-unknown-properties` setting; the app already echoes every loaded field back). Found while checking: the save binds `SaleOrderDTO`, which did NOT have the four fields, so nothing was stored from the web either; added to `SaleOrderDTO` in maleva-backend on 2026-11-18
- [x] 1.2 Confirm `ProductApi.products()` rows carry the product code, name, sale rate and tax used by the Add button - code, name and sale rate yes; NO tax, so the boarding charge line is added with tax 0 (the user edits the line, as for a hand-picked product)

## 2. Rules (pure, tested)

- [x] 2.1 `bloc/boat_or_berth.dart`: constants, `berthOrBoatOf`, `boatNameToSave`, `withProductByCode`, `withoutProductCode`
- [x] 2.2 `bloc/status_steps.dart`: `statusSteps`, `isOffPath` (Z-CANCEL, TBA), no Next for a cancelled job
- [x] 2.3 Tests `test/features/transaction/sale_order_boat_or_berth_test.dart`, `sale_order_status_steps_test.dart`, and the form events in `sale_order_boat_bloc_test.dart`

## 3. Sales order form

- [x] 3.1 State `loadBy`, `boatName`, `offLoadBy`, `offBoatName`; events `BerthOrBoatSelected`, `BoatNameSelected`
- [x] 3.2 Edit load reads the four fields from the loaded master (`berthOrBoatOf` for old orders)
- [x] 3.3 Save body carries the four fields (`boatNameToSave`); test in `sale_order_save_body_test.dart`
- [x] 3.4 Event handlers: loading MALEVA adds `BOARD` at 54; otherwise removes `BOARD`; BOAT alone adds nothing; never on load
- [x] 3.5 View: Berth or Boat and Boat Name toggles on the Loading Vessel and Off Vessel sections
- [x] 3.6 `JobTypeSelected` with a new job type clears the Job Status

## 4. Status picker

- [x] 4.1 `JobAllStatus`: optional `currentStatusId`; step marks from `statusSteps`; other callers unchanged
- [x] 4.2 The sale order form passes the order's status id

## 5. Already in the working tree (2026-11-17, before this plan)

- [x] 5.1 Seal By / B.Seal By follow the `SEAL BY` / `BREAK SEAL BY` ticks (`salesorderadd_tab.dart`)
- [x] 5.2 `GENARAL CARGO` / `GENERAL CARGO` (`salesorderadd_bloc.dart`); air freight job types in both spellings (`airfreight_bloc.dart`)

## 6. Verify

- [x] 6.1 `flutter analyze`: no errors or warnings in the changed files (the app's 156 older warnings are in other files); `flutter test test/features test/core/sale_order`: 1,205 pass
- [ ] 6.2 Owner: after `saleorder-boat-name-02.sql` and the backend deploy, on a device - set BOAT / MALEVA on a Vessel to Vessel job, check the one boarding charge line, save, reopen; open the status picker and check the steps
