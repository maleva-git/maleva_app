## Why

Owner 2026-12-04: Sea Freight Import / Export jobs must choose FCL or LCL; FCL jobs list their container numbers.
The app creates and edits sale orders (job type included), so it reads and writes the same Java fields as the web
(backend change `sea-freight-fcl-lcl`). No backend change for the app.

## What Changes

- `core/sea_freight/`: `SeaFreightApi.jobTypes()` (`GET /api/sale-orders/sea-freight/job-types`), models
  (`SeaContainer`, `SeaFreightDraft`, `SeaJobTypes`, ISO 6346 check — same answers as backend and web).
- `SaleOrderEdit.seaFreight` read from the edit answer; `SalesOrderAddLoaded.loadedSeaFreight` keeps it.
- Sale order add/edit: a "Sea freight" card under Job Type (`SeaFreightCubit` + `SeaFreightCard`, container
  add/edit bottom sheet). Shown only for sea job types; values stay while the job type changes.
- SAVE: a new sea job without FCL/LCL, a garbled or repeated container no. stops the save with a message;
  otherwise `seaFreight` goes in the normal save body. Other job types: body unchanged.

## Impact

New files under `core/sea_freight/` and `features/transaction/salesorder/add/sea_freight/`; small edits in
`sale_order_api.dart`, `salesorderadd_state/event/bloc.dart`, `sale_order_save_body.dart`, `salesorderadd_tab.dart`,
`auth_injection.dart`. Test `test/core/sea_freight/sea_freight_models_test.dart`. Device test by the owner.

## Update 2026-12-04 (owner, same day): LCL has containers; container no. and BL no. are must

- LCL jobs also list their container numbers (one or more), as FCL does; LCL keeps its CBM.
- Once FCL or LCL is chosen (always on a new sea job), at least one container no. and the BL no. are must.
  The BL no. is the job's existing `SaleOrderMaster.BLCopy` (no new column), typed in its own existing BL Copy box
  (owner 2026-12-05: use that field, nothing new). On sea jobs that box is always shown and marked must (red *). Backend checks it in the same save (400 "type the BL no." /
  "type at least one container no.") before anything is written.
- Old jobs that have no FCL/LCL yet still save (owner rule "old jobs always update"); as soon as someone chooses
  FCL/LCL on them, the same must-fill applies.

## Update 2026-12-05 (owner): fewer container boxes

- Each container asks only: Container no. (must), Size, Type, Seal no. (all three optional, marked so on screen).
- Packages, Weight kg and CBM per container are no longer shown on web or app (they repeat the job's Quantity /
  Weight). The table columns and API fields stay (empty), so no SQL change; a value saved earlier is kept on save.
- LCL keeps its one CBM box for the whole job.
