## ADDED Requirements

### Requirement: Cargo Clearance jobs by vessel

The Cargo Clearance screen SHALL list the searched jobs under each vessel, in vessel time order: by the vessel's
earliest ETA among its jobs, else its earliest ETB; vessels with no time after those; jobs with no vessel name
last under "No vessel". Every searched job SHALL be listed. A job with a loading vessel and an off vessel SHALL be
listed under both vessels and SHALL remain one job: one tick, one update, one row when the plan is saved. The
vessel heading SHALL show the vessel's time, name and job count and SHALL stay on top while its jobs scroll.

#### Scenario: Vessel time order
- **WHEN** jobs are on vessels arriving at 12:00, 07:00 and one with no time
- **THEN** the 07:00 vessel is first, the 12:00 vessel second and the vessel with no time last

#### Scenario: Vessel-to-vessel job
- **WHEN** a job has off vessel A and loading vessel B
- **THEN** it is listed under A as Offload and under B as Loading, and ticking either line ticks the job once

#### Scenario: No job is left out
- **WHEN** a job has no vessel name
- **THEN** it is listed under "No vessel"

### Requirement: Cargo Clearance quick filters

The screen SHALL offer day buttons (Today, Tomorrow, 3 days, Week) that search those days, count tiles for jobs,
vessels and changed ETAs, and one chip per port with its job count. A port chip SHALL show only that port's jobs;
an offland job counts at its off vessel's port. The "ETA changed" tile SHALL show only jobs with a changed vessel
time. These filters SHALL NOT change which jobs are ticked or what Save sends.

#### Scenario: Port chip
- **WHEN** the user taps a port chip
- **THEN** only jobs whose loading port or off vessel port is that port are listed, and the vessel count follows

### Requirement: Changed vessel time on Cargo Clearance

The screen SHALL ask the shared `POST /api/vessel-changes/for-jobs` for the searched jobs and mark, in amber, each
job leg whose ETA or ETD differs from the port's schedule, with the port's time, the job's time and the difference
in words. A failed or empty answer SHALL NOT hide the jobs.

#### Scenario: Later arrival
- **WHEN** the job's ETA is 13:15 and the port's ETA for that vessel is 15:30 the same day
- **THEN** the mark reads the port's 15:30, "was 13:15" and "2h 15m later"

### Requirement: Cargo Clearance job sheet

Tapping a job SHALL open a sheet with the job number, customer, job type, both vessels with their ETA, ETB and ETD,
status, person in charge (the server's `PICName`), package, boarding officers and remarks. A user with the edit
right SHALL see an Update button that opens the Sale Order Update sheet for that job.

#### Scenario: Update is visible
- **WHEN** a user with the edit right taps a job
- **THEN** the sheet shows an Update button, and tapping it opens the Sale Order Update sheet
