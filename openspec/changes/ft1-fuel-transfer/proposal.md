## Why
Owner 2026-11-30: at the ports (Westport, Northport, Southport, PTP) a driver takes fuel out of his truck's tank and puts
it into a forklift or another truck. The driver records it on the spot in the app. Backend: maleva-backend change
`ft1-fuel-transfer` (shared `/api/fuel-transfers`, the same API the web Fuel Entry page uses; company and driver from the
token, a driver limited to his own truck on the server). No .NET source (new feature).

## What Changes
- Driver Fuel tab: a **Fuel transfer** section below the fills with a FUEL TRANSFER button and **My fuel transfers**
  (the month the tab shows, newest first: date time, port, to vehicle, litres, done by; delete with a confirm).
- Form: date + time (default now), From = the driver's own truck (read only, `myTruckId` in `vehicles`), To (forklifts
  first, never the From truck), Port (from `ports`; filled from the To vehicle's `homePort` when empty), Litres (> 0,
  max 1000), Done by (searchable `people`, the signed-in driver `me` first and pre-chosen), Remark (optional).
- Save off with "No truck assigned, ask the office" when `myTruckId` is null, and with "Fuel transfers can be saved once
  the office runs the update (ft-01)." when `ready` is false. Server refusals shown as sent.
- `core/fuel/fuel_transfer_api.dart` reads the Java fields as they are; registered in `auth_injection.dart`.
- No backend change, no new package, no photo yet (`photoPath` sent as null).
