# sa4-staff-work-time: design
- `RtiApi.askWorkTime()` (any failure = false), `setRouteActivityStatus(..., {workTime})`, `workTimeParam`.
- `UpdateRtiStatus.workTime`; the bloc passes it on.
- `work_time_picker.dart`: `pickWorkTime` (date + time pickers), `workTimeProblem` (same limits as the server).
- `RtiRouteActivitiesTab._send`: asks before any non-pending step when `_askWorkTime`.
