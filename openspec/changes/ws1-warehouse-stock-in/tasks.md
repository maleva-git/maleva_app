- [x] 1 API + models + role rule (`lib/core/warehouse_stock/warehouse_stock_api.dart`), DI
- [x] 2 Page, form, list, label view (`lib/features/warehouse_stock/`), route, side menu entry
- [x] 3 Test `test/features/warehouse_stock/warehouse_stock_test.dart`; flutter analyze clean on the new files
- [x] 4 Role 700 home (owner 2026-11-17 "Yes, add it"): `lib/features/warehouse_stock/warehouse_dashboard_page.dart`
  (`/dashboard/warehouse`: greeting, **Stock in** and **Stored cargo** buttons, bell, Driver mode for a linked driver,
  sign out, shared side menu); `dashboardRouteFor` maps 700 to it (every other role unchanged); `WarehouseStockPage`
  takes an optional `initialTab` (default 0, Stock in). Tests `test/features/warehouse_stock/warehouse_dashboard_test.dart`
  + `test/features/auth/dashboard_routes_test.dart`; flutter analyze clean
- [x] 6 Stock out (ws1-02): model + calls (`status`, `piecesTotal`, `piecesLeft`, `outs`, `canUndo`; list `status`;
  `stockOut`, `undoOut`, `outPhoto`; `piecesCount` on save); ws1-02 message in plain words
- [x] 7 Stored tab: filter In store / Part out / Out / All, status chip per row, Stock out on rows not out
- [x] 8 Label view: status + pieces left, Stock out, out history (photo thumbnail, Undone + reason), Undo only from
  `canUndo` with a required reason; `warehouse_stock_out_page.dart` (All / Part, reason, ship or truck, time, photo,
  note); stock-in "Number of pieces"
- [x] 9 Tests `test/features/warehouse_stock/warehouse_stock_out_test.dart` (+ form test sends `piecesCount`);
  `flutter test test/features/warehouse_stock` all pass; flutter analyze clean
- [ ] 10 Owner: after SQL ws1-02 + backend deploy, phone test: stock out All / Part, photo from camera and gallery,
  back-dated time, Undo the same day (and none on an older out), filters, ws1-02 message before the SQL
- [ ] 5 Owner: device test (camera, gallery, upload size, label, QR) after backend deploy + SQL ws1-01; sign in as a role 700 user: the warehouse dashboard opens, both buttons work
