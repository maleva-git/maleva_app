## Contract
Shared Java `/api/warehouse-stock` (maleva-backend `openspec/changes/ws1-warehouse-stock-in/design.md`), wrapper
`{IsSuccess, StatusCode, Message, Data1}`; fields read as Java sends them (`JobOption`, `Item`). Photo and QR are raw
bytes, fetched with the signed-in Dio (`ResponseType.bytes`) and shown with `Image.memory`; a JSON refusal on those is
decoded so its message is kept (the mail monitor PDF pattern). Fetched photos / QR codes are kept in memory per item.

## Photo
`image_picker` (already used) with maxWidth/maxHeight 1600 and quality 80. Dio sends a file as
`application/octet-stream` by default and the server takes only `image/*`, so the part carries `image/jpeg` (or png /
webp / heic by extension).

## Where
Side menu (the CS Workload pattern), because the roles spread over the admin (100/200/400), sales (300) and boarding
(500/600) dashboards. Role 700 had no app dashboard (sign-in went to the unauthorized page); the owner
said "Yes, add it" (2026-11-17), see Role 700 home below. Tabs stay alive (the form keeps the photo when Stored is opened).

## Role 700 home
`dashboardRouteFor` sends role 700 (WAREHOUSE, not a driver) to `/dashboard/warehouse`, `WarehouseDashboardPage`:
the shared app bar (title, user name), a greeting card, and two big buttons that push `WarehouseStockPage` with
`initialTab` 0 (**Stock in**) or 1 (**Stored cargo**). App bar: the bell, Driver mode (only for a linked driver) and sign
out, as on the other office dashboards; drawer: the shared `Menulist` (the server's menu rows for the user's RulesType,
Purchase Requests, Warehouse Stock In, Troubleshoot). No tabs from other roles. The old unrouted
`dashboard/warehouse_dashboard/` (spot sale, inventory, leave, IR tabs) is left untouched and still not routed.
Server, read only: mobile sign-in has no role check (any active EmployeeMaster row); `/api/employee-notifications/mine`
and `/api/vessel-changes/alerts` take any employee token; `/api/warehouse-stock` allows 700 (`warehouse-stock.role-ids`);
700 is not a limited role. No backend change.

## Stock out (ws1-02)
Built against the backend as built (maleva-backend `openspec/changes/ws1-warehouse-stock-in/design.md`, "API contract
(stock out)", and `WarehouseStockController` / `WarehouseStockService.Item` / `Out`). Nothing in the backend or web
changed for the app.

- **Model** (`warehouse_stock_api.dart`): `WarehouseStockItem` gains `status`, `piecesTotal`, `piecesLeft`, `outs`
  (absent in the list → empty); `WarehouseStockOut` reads `id, outAt, pieces, reason, shipOrTruck, note, hasPhoto,
  byName, undone, undoneAt, undoReason, canUndo` as sent. `WarehouseStockResult` = item + the wrapper's `Message`
  (the out and undo answers carry "Stock out saved. …: 2 of 5 left." which the screen shows).
- **Calls**: `list(q, status)` sends `status` from `WarehouseStockFilter` (IN_STORE default, PART_OUT, OUT, ALL);
  `stockOut(id, fields, photo)` multipart with the fields from `WarehouseStockApi.outFields` (empty `pieces` = all,
  empty `outAt` = now) and the photo with an image content type as stock in; `undoOut(outId, reason)` JSON body;
  `outPhoto(outId)` raw bytes kept in memory per out; `save(..., piecesCount)`.
- **Checks on the phone** (the server's words, from the web's `stockOut.ts`): part pieces a whole number 1..left,
  a reason, an OUT item refused; stock-in number of pieces empty or 1–100000. The server checks again and its
  messages are shown as sent.
- **Undo**: shown only from `canUndo` (the app never works out the Malaysia day); a dialog asks why and refuses an
  empty reason. Undone outs stay, struck through, with "Undone <time>: <reason>".
- **Time**: the out time shows "Now" and is sent empty unless the user changes it (date then time picker, no later
  than today, not before the date in); a picked time is sent as Malaysia wall-clock `yyyy-MM-ddTHH:mm` (UTC+8).
- **Set-up**: "ws1-02" / "Stock out is not set up" → `WarehouseStockSetup.outSqlNotRun`, a plain message; checked
  before the ws1-01 rule because both texts say "not set up yet".
- **Screens**: Stored tab filter chips + row status chip + row Stock out (not OUT); label view status card with pieces
  left and Stock out, Out history section (photo thumbnail, tap to enlarge); `WarehouseStockOutPage` (full page, not a
  sheet, so the keyboard and pickers have room) pops with the result; the caller refreshes and shows the message in a
  SnackBar. The label view calls `onChanged` so the Stored list reads again.
