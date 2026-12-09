# Design

- **Data layer** `VesselScheduleApi` (Dio, `JavaResponse`): one method per endpoint, answers as lists of maps.
  Models read Java's camelCase fields directly (`VesselRow`, `VesselJobLeg`, `VesselHistoryRow`, `VesselTimeChange`);
  no legacy adapter. A 1900 date is "no date". Times go back as `yyyy-MM-ddTHH:mm:00`.
- **Pure logic** in `vessel_schedule_models.dart` (sort, filters, time order, grouping), the same rules as the web's
  `scheduleView.ts`, unit tested.
- **State**: `VesselScheduleCubit` (rows + open changes + filter + search). The edit sheet keeps its own draft; the
  list is read again after a save.
- **Job mark**: `VesselTimeChangeStore` (one read shared by all cards, kept two minutes) + `JobTimeChangeMark`.
- **Scope on the phone**: change times and SCN only. New rows, vessel name, port and remove stay on the web, so the
  phone screen stays simple and the vessel master suggestions are not rebuilt in the app.
- **No backend change** for the app (owner's rule): the endpoints are employee endpoints already.
