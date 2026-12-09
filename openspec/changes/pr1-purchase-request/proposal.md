## Why
Owner 2026-11-12: every employee asks before buying anything, from the phone too; procurement people approve and close.
The app uses the shared Java `/api/purchase-requests` exactly as the web does (maleva-backend openspec change
`pr1-purchase-request`); nothing is reshaped for the app.

## What Changes
- `lib/core/purchase_request/purchase_request_api.dart`: models read the Java fields as they are (`fromJava`), and the
  calls me / list / detail / create (multipart) / cancel / approve / reject / bought (multipart) / send-back / close.
- `lib/features/purchase_requests`: list page (status chips with counts, search, All / My switch for procurement,
  cards with estimate / approved / bill), form page (A information, B item cards with totals, C purpose, D documents; grand total and Send at the bottom), detail page (status, four steps, what to do next, action buttons the
  server allows, the form, documents, history) and bottom sheets for approve, reject / send back, add the bill, close.
- Side menu tile "Purchase Requests" for every employee (not drivers); route `/purchase_requests`. Role 1900 opens
  `/dashboard/procurement` (the same page with the side menu). `WorkJobs.procurement`.
- A notice or push of kind `PURCHASE_REQUEST` opens the page.
- Documents and the bill are a camera photo, gallery photos or a PDF from the phone (`file_selector`, already in the
  app; owner 2026-11-12). A PDF opens outside the app.

## Impact
`app_router.dart`, `auth_injection.dart`, `dashboard_routes.dart`, `menulist.dart`, `notification_routes.dart`,
`mail_monitor/mine/push_route.dart`, `work_jobs.dart`. No new package.
