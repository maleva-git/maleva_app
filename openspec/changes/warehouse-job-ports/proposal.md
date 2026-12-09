## Why
Owner 2026-12-04: "add the same dashboard in the app for zbentry": the app home of a ZB entry (role 1800) sign-in is
the same dashboard as the web `/my-home`: a button per page the person has (New ZB Entry, ZB List, Truck & Driver
Details, Warehouse Stock In) and, with the Warehouse extra job, their port's warehouse numbers and missing stock in.
Backend + server port filter: maleva-backend `openspec/changes/warehouse-job-ports`.

## What Changes
- `features/limited_home/limited_access_api.dart`: `GET /api/limited-access/me` (the web's call, open to every limited
  sign-in), read as it answers (`limited`, `packs[].key/label/menu[].label/path`).
- `features/limited_home/limited_home_page.dart` (`LimitedHomePage`), route `/dashboard/zb_entry` (was Truck & Driver
  Details): greeting; **My work** = one button per pack menu item. Pages the app has open in the app (Truck & Driver
  Details, Warehouse Stock In, Purchase Requests); the others (New ZB Entry, ZB List) open the web page
  (`AppConfig.webBaseUrl` = https://maleva.my) in the browser, marked "opens on the web". **My warehouse** (pack
  `WAREHOUSE_STOCK`): Stock in, Stored cargo and the existing `WarehouseBoardView` (in store, today in / out, waiting
  long, missing stock in with jobs, ships coming, today, last 7 days, cargo age). Pull to refresh. Sign out; no bell.
- The earlier Warehouse card on Truck & Driver Details and the limited mode of the warehouse dashboard are removed (the
  home replaces them).
- No new API, no backend change for this part.

## Not in this change
- The ZB form and ZB list are not in the app yet (web only, about 1,100 lines on the web): their buttons open the web.

## Tasks
- [x] Code + `test/features/limited_home/limited_home_page_test.dart` (5); 445 tests pass in the touched areas; analyze
      clean on changed files
- [ ] Owner: backend first; new app build; ZBENTRY person signs in again; device test
