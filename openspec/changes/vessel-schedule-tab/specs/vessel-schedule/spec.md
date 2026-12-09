## ADDED Requirements

### Requirement: Vessel Schedule tab

The Admin dashboard, the Customer Service (Sales) dashboard and the CEO quick access SHALL offer a "Vessel
Schedule" screen that lists the company's vessel rows from the shared Java `GET /api/vessel-entries`: vessels still
to come first by nearest ETA, then rows with no ETA, then past vessels latest first. It SHALL offer a search and the
filters All, Today, Next 3 days, This week, Not seen, Port differs and No SCN, each with its count.

#### Scenario: Nearest vessel first
- **WHEN** two vessels arrive tomorrow and in four days
- **THEN** tomorrow's vessel is listed above the other

### Requirement: Changed times to see

The screen SHALL show on top the vessel times changed on the user's jobs that are not marked seen
(`GET /api/vessel-time-changes/open`, rows with `mine`), with the old and new time, the reason, who changed it and
the job numbers, and a **Seen** button that posts those ids to `POST /api/vessel-time-changes/seen`. Rows with
`forLeader` SHALL be shown without a Seen button. A failed read of this list SHALL NOT hide the vessels.

#### Scenario: Seen
- **WHEN** the user taps Seen on a vessel's changes
- **THEN** the ids the user may mark are sent and the entry leaves the list

### Requirement: Change a vessel's times

Tapping a vessel SHALL open a sheet to change its SCN, ETA, ETB and ETD, with quick shift buttons (−1d, −6h, +6h,
+12h, +1d) that move the times that are set together, "Use port time" when the server sends the port's time, a
warning (not a block) when the times are out of order, and the row's History. Save SHALL send the whole row to
`POST /api/vessel-entries/save`. When a time changed and the vessel has open job legs
(`GET /api/vessel-entries/{id}/job-legs`), Save SHALL first show every leg with `sameVoyage` legs ticked and an
optional reason; the ticked legs are sent as `jobLegs` and the reason as `reason`. Leaving that page saves nothing.

#### Scenario: One day later with jobs
- **WHEN** the user taps +1d and Save, and confirms the ticked jobs
- **THEN** the row is saved with ETA, ETB and ETD one day later and the ticked legs in `jobLegs`

### Requirement: Mark on the job

The Sale Update job card SHALL show a red "Vessel … changed" mark when the job has a changed time not seen yet.
Tapping it SHALL show the change, and Seen when the user may mark it. A job without such a change shows nothing.

#### Scenario: Job without a change
- **WHEN** a job has no open time change
- **THEN** its card is as before
