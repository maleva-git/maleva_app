## Why

Owner / CEO 2026-11-10: regular customers slow down and nobody is warned. The model card (ML engineer, rule v1) was
approved and built as one shared Java API (`maleva-backend` change `customer-slowing-warning`, `GET /api/customer-slowing`)
and a web page. Owner: "Yes, add to app". No .NET source (new feature); the API is not reshaped for the app.

## What Changes

- New screen **Customers Booking Less** (`/customers/slowing`, the same path as the web page and the notice link):
  summary, level chips (All / HIGH / MEDIUM / LOW), one card per customer (normal → last 3 months, jobs missing, last
  job, job type dropped, handled by). Pull to refresh. Read only.
- CEO screen Quick Access: new button **Booking Less** after Customer Master.
- The Monday notice (`CUSTOMER_SLOWING`) opens the screen from the bell list and from a push.
- `CustomerApi.slowing()` reads the Java `ApiResponse` `Data1` as it is.

## Impact

`lib/features/customer_master/slowing/` (new), `lib/core/lookups/customer_api.dart`, `lib/core/router/app_router.dart`,
`lib/features/notifications/notification_routes.dart`, `lib/features/mail_monitor/mine/push_route.dart`,
`lib/features/dashboard/ceo_dashboard/view/ceo_go_to.dart`; tests.
