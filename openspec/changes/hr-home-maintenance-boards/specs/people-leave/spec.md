## ADDED Requirements

### Requirement: HR home with maintenance boards
An HR sign-in (role 800) SHALL open the HR home, which shows the people numbers from the shared
`/api/home-metrics/people`, a Driver Maintenance and a Truck Maintenance entry with red and yellow counts from the shared
`/api/fleet/maintenance-dashboard`, and an entry to the full admin tabs.

#### Scenario: HR signs in
- **WHEN** a user with role 800 signs in or a session is restored
- **THEN** the app opens `/dashboard/hr`

#### Scenario: Driver Maintenance board
- **WHEN** HR opens Driver Maintenance
- **THEN** the board shows Expired, within 5 days and within 10 days counts for drivers, one card per driver, and a
  switch to the trucks list; tapping a counter shows only that colour
