## Why
Owner 2026-11-24: the phone must ring 30 minutes before a vessel's ETB for the port's boarding officers, the jobs' CS
people, their team leaders and the Super Admins (not the CEO), and show the vessel, ETB, job numbers and employee names.
The backend change `vessel-berth-alarm` (maleva-backend) sends the push; this change makes the app ring and show it.

## What Changes
- Android channel `com.kassapos.maleva.berth.alarm` (alarm tone `rti_alarm`, alarm volume, long vibration); while the
  app is open the notice is insistent. iOS plays `rti_alarm.caf`, time-sensitive.
- Ring screen `/vessel_berth_alarm/:id` (and `/vessel_berth_alarm` = my alarms): vessel, ETB + minutes left, port,
  jobs (job no · Loading/Off · employee), who rang (✔ when pressed), big I GOT IT button.
- Tapping the push or the bell notice opens the ring screen; a push that arrives while the app is open opens it at once.
- Reads the shared Java `/api/vessel-berth-alarms` fields as they are (no mapping).
