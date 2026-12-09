## Shape
- `vesselreport/model/boarding_rules.dart` (pure Dart): row adapter to `VesselPlanningWebModel`, leg choice per job,
  vessel groups (reuses `VesselGroup` / `VesselLine` and time helpers from Cargo Clearance's `clearance_rules.dart`),
  counts, allowed status ids, the status-only update body. Unit tested.
- `vesselreport/view/boarding_vsl_view.dart`: the officer screen (light theme, Material 3), status sheet with Undo.
- `vesselreportview_tab.dart`: when `WorkJobs.current().isBoarding`, builds `BoardingVslView`; otherwise unchanged.
  "Times, officers" opens the existing `_VesselCard._showVesselEditSheet`.
- Status save calls `SaleOrderApi.vesselUpdate` directly (the sheet needs the result for Undo), then reloads.

## Rules worth stating
- Viewed day: Today view = today, Tomorrow view = tomorrow (the data range stays as today's call).
- Leg day = ETA, else ETB, else ETD of that leg.
- Done (counts and dimming): `isDoneStatus` of Cargo Clearance (DELIVERY DONE, ONBOARD DONE, COMPLET, WAITING FOR
  POD, WAITING FOR BILLING).
