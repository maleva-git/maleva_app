## Why
Owner 2026-11-17: Warehouse Stock In on the phone, so the port team takes the photo at the box. Without a photo it
cannot be saved. Backend: maleva-backend change `ws1-warehouse-stock-in` (shared `/api/warehouse-stock`, the same API
the web page `/warehouse-stock-in` uses; photo required on the server too). No .NET source (new feature).

## What Changes
- Side menu entry **Warehouse Stock In** for roles 100, 200, 300, 400, 500, 600, 700 (the backend's
  `warehouse-stock.role-ids`, Super Admin = 100), never a driver. Route `/warehouse-stock-in` (the web's path).
- Page with two tabs: **Stock in** (job search 2+ letters, job details read only, where stored required, pieces
  optional pre-filled from the job, photo required: camera first, gallery second, preview, retake, shrunk to 1600 px
  JPEG on the phone; Save off until job + where stored + photo; running number shown after saving, "Show label") and
  **Stored** (thumbnail, running no, port, job, customer, where stored, date; search; pull to refresh).
- Label view: big running number, port name, details, photo, QR from `GET /{id}/qr`. On screen only, no printing.
- "Run ws1-01 first" and "switched off" answers shown in plain words; every other server message shown as sent.
- `core/warehouse_stock/warehouse_stock_api.dart` reads the Java fields as they are; registered in `auth_injection.dart`.
- Role 700 (warehouse) gets its own home, `/dashboard/warehouse` (owner 2026-11-17 "Yes, add it"): greeting plus
  **Stock in** / **Stored cargo** buttons; before, 700 went to the unauthorized page.
- No backend change, no new package; iOS camera / photo text mentions stored cargo.
- **Stock out (ws1-02, owner 2026-11-17)**, against the backend as built (backend design "API contract (stock out)"):
  Stored tab filter In store (default) / Part out / Out / All sent as `status`; a status chip per row (In store /
  Part out "2 of 5 left" / Out) and a Stock out button on rows not out; the label view shows the status and pieces left,
  Stock out, and the out history with Undo only when the server says `canUndo` (asks why, never without a reason);
  a Stock out page (All / Part 1..left, reason, ship or truck pre-filled with the loading ship, date/time defaulting to
  now, photo REQUIRED (owner 2026-11-17) camera first, optional note); stock-in "Number of pieces" sends `piecesCount`. "Run ws1-02
  first" in plain words. No backend or web change.

## Edit + change history (owner 2026-11-17)
Item page: Edit button (In store / Part out) opens the Edit page (where stored, port, new photo, pieces before any stock
out, reason, "What will change", Cancel on the same day before any stock out) using the shared Java
`PUT /api/warehouse-stock/{id}` and `POST /{id}/cancel`; a Change history section (`GET /{id}/changes`) shows each save
with who, when, old → new (photos side by side) and the reason. Cancelled items show a Cancelled chip; no stock out.
