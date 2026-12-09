## ADDED Requirements

### Requirement: CS job board on the phone
The app SHALL show the CS job board from the shared `GET /api/cs-board` for the CS roles (100, 200, 300), opened from
the Job Board button on the Sales and Admin dashboards, with tabs for the caller, each teammate, the team (a leader),
everyone and the saved views; SHALL cut the rows into the same sections as the web board (own group first, then the
computed sections); and SHALL edit a row only through the same endpoints as the web (`/fields`, `/events`, `/extra`,
`/mark`, enquiry confirm / cancel). The app SHALL NOT offer "Billed".

#### Scenario: My jobs
- **WHEN** a CS member opens the Job Board
- **THEN** the board of the caller is asked (`scope` me) and shown in coloured sections with counts, enquiries showing "No job yet"

#### Scenario: A follow-up is due
- **WHEN** a row's follow-up date is today or past and v2 is ready
- **THEN** its next step is shown in red and the "Follow-ups due" chip counts it

#### Scenario: Before the v2 SQL
- **WHEN** the board answers `v2Ready` false
- **THEN** next step, group, extra fields, saved views and to-dos are hidden and the rest works

#### Scenario: A colleague's board
- **WHEN** a write on a colleague's row answers 403
- **THEN** the screen shows "View only" and nothing is changed
