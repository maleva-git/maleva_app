# sa4-staff-work-time: staff agent picks the work time (owner 2026-11-18)
A staff agent picks the day (today or up to 3 days back) and the time when he marks a stop's done step (SEALED, SEAL
BROKEN, COMPLETED). Nobody else is asked. Cancel saves nothing. The app asks only when the shared
`GET /api/forwarding-jobs/staff-agents/me` says `askTime`, and sends `workTime` to the existing
`PUT /api/rti-route-activities/{id}/status`. Backend change: maleva-backend sa4-staff-work-time.
