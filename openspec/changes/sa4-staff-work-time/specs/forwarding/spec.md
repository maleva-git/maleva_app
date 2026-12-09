## ADDED Requirements

### Requirement: Staff agent picks the work time
The app SHALL ask a staff agent (server `askTime`) for the day and time of the work before it sends a done step of a
route stop, SHALL send it as `workTime`, and SHALL NOT ask other employees.

#### Scenario: Staff agent marks a stop done
- **WHEN** a staff agent marks a stop COMPLETED and picks 18/11/2026 19:30
- **THEN** the app sends the status with `workTime=2026-11-18T19:30:00`

#### Scenario: Cancelled
- **WHEN** the staff agent cancels the picker
- **THEN** nothing is sent and the stop keeps its status

#### Scenario: Not a staff agent
- **WHEN** the server says `askTime` is false
- **THEN** the app sends the status without asking
