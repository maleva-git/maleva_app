# Vessel Schedule tab in the app

## Why
The owner (2026-11-11) wants the web's Vessel Schedule on the phone, easy to use: see the vessels, change a
vessel's time, choose the jobs that follow, and mark a changed time as seen. Until now the app only got the push.

## What changes
- New tab **Vessel Schedule**: on the Admin dashboard (after Customer), on the Customer Service (Sales) dashboard
  (second tab), and as a CEO quick access place.
- The list: vessels by nearest ETA, search, filter chips (All, Today, Next 3 days, This week, Not seen, Port differs,
  No SCN). On top, "Vessel time changed on your jobs" with **Seen** (and, for a leader, what their people have not seen).
- Tap a vessel: a sheet to change SCN, ETA, ETB, ETD; quick shift buttons that move the three times together;
  "Use port time"; a warning when the times are out of order; History.
- Save with a changed time opens "Which jobs get the new times?": every open job of the vessel, the same voyage
  ticked, an optional reason. Back saves nothing.
- A red "Vessel ETA changed" mark on the Sale Update job card; tap shows the change and Seen.
- Adding a new vessel, the vessel name, the port and removing a row stay on the web.

## APIs (shared Java, no backend change)
`GET /api/vessel-entries`, `POST /api/vessel-entries/save`, `GET /api/vessel-entries/{id}/job-legs`,
`GET /api/vessel-entries/{id}/history`, `GET /api/vessel-time-changes/open`, `POST /api/vessel-time-changes/seen`.
These are new shared APIs of the backend change `vessel-entry`; the .NET system has no such screen, so nothing was
migrated. The app reads the Java fields as they are.

## Impact
New folder `lib/features/vessel_schedule/`; one DI line; three dashboard files and the Sale Update card get one
entry each. No existing screen's behaviour changes.
