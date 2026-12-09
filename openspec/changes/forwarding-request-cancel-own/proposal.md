# Request FW sheet: cancel my own request

Owner, 2026-12-03 (the same as the web sale order's Request forwarding window).

## What changes
- On the sale order's Request FW sheet, each request the signed-in employee asked for shows a cancel button
  (`cancel-request-<id>`), until the request is released or cancelled. A confirm step comes first.
- It calls the shared Java API `PUT /api/forwarding-requests/{id}/cancel` (already used by the Forwarding Requests
  page). No API change. The row stays in the list as cancelled; the forwarding team gets the bell from the server.
- "Own request only" is a screen rule (`canCancelOwnRequest`); the server accepts a cancel from any employee, as before.

## Files
- `lib/features/forwarding_requests/bloc/request_forwarding_cubit.dart` (`canCancelOwnRequest`, `cancel`)
- `lib/features/forwarding_requests/view/request_forwarding_sheet.dart`
- `test/features/forwarding_requests/forwarding_requests_test.dart`
