## Context

- Web reference (source of the rules, all 2026-11-17, `maleva-front-end/src/features/sale-order/`):
  `model/boatOrBerth.ts` (choices, load and save rules), `model/portItems.ts`
  (`withProductByCode`, `withoutProductCode`), `hooks/useSaleOrder.ts` (when the item lines change),
  `utils/statusSteps.ts` (steps; Z-CANCEL and TBA off the path), `hooks/useSaleOrderForm.ts`
  (job type change clears the status).
- Legacy: `SaleOrder.js` had the BOAT box (`BoatList` MALEVA / AGENT), filled row 0 with
  `FillItemsCode('BOARD', 0, 54)` and cleared row 0 otherwise; it never saved the choice and had no
  Berth choice. The web replaced "overwrite row 0" by "its own line" on purpose; the app follows the web.
- App today: `salesorderadd_bloc.dart` `_applyVisibility` already reads the job type's ticks;
  `sale_order_save_body.dart` spreads `s.loadedMaster` first, so unknown master fields round-trip.
- Backend: `SaleOrderMasterDto` fields `loadBy`, `offLoadBy`, `boatName`, `offBoatName`
  (plain JSON names). No backend change in this plan.

## Decisions

1. **Pure rules in two small files, tested without widgets.**
   `bloc/boat_or_berth.dart`: constants, `berthOrBoatOf(saved, boatName)`, `boatNameToSave(choice, name)`,
   `withProductByCode(lines, ids, products, code, {rate})`, `withoutProductCode(lines, ids, code)`.
   `bloc/status_steps.dart`: `statusSteps(statuses, currentStatusId)` returning step number and state
   per status id; `isOffPath(name)` for Z-CANCEL / TBA. Same names and rules as the web files, so the
   two can be compared line by line.

2. **State**: four strings on `SalesOrderAddLoaded` - `loadBy`, `boatName`, `offLoadBy`, `offBoatName` -
   with `copyWith` and `props`. Events `BerthOrBoatSelected(side, value)` and `BoatNameSelected(side, value)`.

3. **Item lines change in the event handlers only.** The edit-load path builds the state directly and
   never dispatches these events, so opening an order cannot touch its lines (the web needed a guard
   for this; here the structure gives it).

4. **Products by code** from `ProductApi.products()` (shared Java list already used by the product
   picker). The line is built with the same helper the Add button uses (`_buildProduct`-equivalent
   with quantity empty), then `_recalculate`. If the product is missing: a snack bar, nothing added.

5. **Control**: a two-segment toggle (BERTH | BOAT) and, under it, a two-segment toggle
   (MALEVA | AGENT) - one tap each, no search page for two choices. They sit at the top of the
   Loading Vessel and Off Vessel sections and show whenever the section shows. Disabled by the same
   field-permission map as the section's other fields (`restrictedIds`).

6. **Status picker**: `JobAllStatus` gets an optional `currentStatusId`. Null (every other caller) =
   today's rows. Given = each row gets a trailing mark from `statusSteps`. The list order is the
   server's (`JobStatusDetails.Sort`); the picker does not sort.

7. **Job type change**: `JobTypeSelected` with a new id also sets `txtJobStatus: ''`, `statusId: 0`.
   The edit-load path is separate and keeps the stored status.

## Risks

- **Old backend**: unknown JSON fields are ignored by the Java save (to confirm in
  `SaleOrderMasterDto` / object mapper settings as task 1.1). If they are rejected, the app must send
  the fields only when the loaded order carried them.
- **Product code `BOAT` / `BOARD` missing or inactive** in a company: nothing is added and the user is told.
- **No device run here**: verification is `flutter analyze` and unit tests; the owner tests on a device.
- **Restricted employees** (`restrictedIds`) see the new controls disabled, like the rest of the section.

## Found while building (2026-11-18)

- The Java save binds `SaleOrderDTO`, not `SaleOrderMasterDto`. The four fields were only on the latter, so the
  web's Berth or Boat choice was read back but never stored. `SaleOrderDTO` now has them (maleva-backend).
- The shared product list has no tax, so the boarding charge line is added with tax 0.
- The step enum is `JobStepState`: Flutter's material library already has a `StepState`.

## Open question for the owner

1. Off vessel side Boat Name MALEVA: no item line is added (as on the web). Should it add one?

Settled 2026-11-18: picking BOAT adds no item line; only Maleva's boat on the loading side brings the
boarding charge.
