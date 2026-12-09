# Sale order: Vessel Status (app)

## Why
The web sale order got a Vessel Status choice per vessel side on 2026-11-24. The owner asked for the same in the app
(approved in chat, 2026-11-24).

## What changes
- Sale Order form, Loading Vessel section and Off Vessel section: a "Vessel Status" switch with PUMPING, ON ARRIVAL,
  BOAT SUPPLY (one tap; tapping the picked one again clears it). Enabled with the section's port field, like Berth or Boat.
- Read from and saved to the shared Java sale order API as it is: `loadVesselStatus`, `offVesselStatus`. No backend change
  for the app.
- A note only: no item line, charge or status depends on it.

## Needs first
`maleva-backend/src/main/resources/db/saleorder-vessel-status-01.sql` and the backend with the two fields.
