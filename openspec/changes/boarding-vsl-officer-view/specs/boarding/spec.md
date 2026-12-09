## ADDED Requirements

### Requirement: Boarding officer vessel list

For a boarding user the VSL tab SHALL list every loaded job under its vessel, vessels in time order by the job's own
ETA (else ETB), undated vessels after dated ones and jobs with no vessel name last. It SHALL NOT show the port
schedule's changed times. Vessels before today SHALL be shown under "Earlier days".

#### Scenario: No job is left out
- **WHEN** the data call returns a job with no vessel name
- **THEN** the job is listed under "No vessel"

#### Scenario: Vessel time order
- **WHEN** jobs are on vessels at 12:00 and 07:00 today
- **THEN** the 07:00 vessel is listed first

### Requirement: Vessel-to-vessel job on the officer list

A job with an off vessel and a loading vessel SHALL be listed under each vessel whose day is the day being viewed,
and under the nearer vessel when neither is. Each listing SHALL name the job's other vessel.

#### Scenario: Offload done earlier
- **WHEN** today is viewed, the off vessel was last week and the loading vessel is today
- **THEN** the job is listed once, under the loading vessel, with a line naming the off vessel

### Requirement: Only the day's work

The officer list SHALL show only work whose vessel day is the day being viewed and whose leg is not over, and SHALL
keep work with no date or no vessel at the end. When all the day's work is over it SHALL say so.

#### Scenario: Done work leaves
- **WHEN** a loading job of today is in DELIVERY DONE
- **THEN** it is not listed, and the Done count includes it

#### Scenario: Older open work
- **WHEN** an open job's vessel day was last week
- **THEN** it is not on today's list

### Requirement: Done in one tap with photos

Every job row SHALL offer Photo and Done. Done SHALL save the leg's done status only (offload 28, otherwise 5), with
no dates and the job's officers unchanged, remove the row at once and offer Undo for 5 seconds. When the job has
boarding photos the boarding mail SHALL be sent only after the Undo time, and not at all when Undo is used.

#### Scenario: Undo before the mail
- **WHEN** the officer taps Done and then Undo
- **THEN** the old status is saved back and no boarding mail is sent

### Requirement: One-tap status

The status sheet SHALL offer the statuses a boarding officer may pick for that leg as buttons (offload 10 and 28,
loading 7 and 5), to every boarding officer. Tapping one SHALL save only the status: no date is sent and
the job's boarding officers are sent unchanged. After a save an Undo SHALL set the previous status back.

#### Scenario: Status keeps the dates and officers
- **WHEN** the officer taps a status
- **THEN** the update sends the new status id, no dates, and the job's current loading and off-vessel officers

### Requirement: Coming vessels on the Pre Alert tab

For a boarding user the Pre Alert tab SHALL list the vessels coming to their own ports tomorrow (or the next 3 or 7
days when chosen), day by day, vessels by the job's time, jobs read only, and SHALL open the Pre Alert PDF form from a
PDF button. A failed load SHALL say so and SHALL NOT read as "no vessel".

#### Scenario: Tomorrow's vessels
- **WHEN** a job's loading vessel arrives tomorrow at one of the officer's ports
- **THEN** the vessel is listed under "Tomorrow" with the job, and a job of the day after is not
