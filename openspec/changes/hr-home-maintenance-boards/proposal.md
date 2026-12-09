## Why
Owner 2026-11-27: HR needs Driver Maintenance and Truck Maintenance on the phone, like the web (`/dashboard/hr` buttons,
`/dashboard/driver-maintenance`, `/dashboard/maintenance`), on its own HR home with better design and live data.
No .NET source: the shared Java APIs already exist and the web uses them.

## What Changes
- Role 800 (HR) opens a new home `/dashboard/hr` instead of the admin dashboard: greeting, People numbers
  (`GET /api/home-metrics/people`), Driver Maintenance and Truck Maintenance tiles with live red / yellow counts,
  and "All HR tabs" (pushes `/dashboard/admin`, so every tab HR had before is still one tap away).
- New Driver / Truck Maintenance board (one page, opens on drivers or trucks): header with "x of y drivers/trucks",
  traffic-light counters (Expired / within 5 days / within 10 days, tap to filter), Drivers / Trucks switch, one card per
  record (colour bar, plate or licence, soonest day in words) that expands to each date. Read only.
- `core/fleet/fleet_maintenance_api.dart` reads `GET /api/fleet/maintenance-dashboard` (horizon 10, critical 5, the web's
  numbers) and `/api/home-metrics/people` with the Java field names as they are; registered in `auth_injection.dart`.
- No backend change (both endpoints already serve any signed-in office user, company scoped); no new package.
