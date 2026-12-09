## ADDED Requirements

### Requirement: Agent gives the release no of a clearance FW job typed by hand
The forwarding agent's Route activities tab SHALL list, above the RTI stops, the agent's own K1 / K2 clearance stops of FW
jobs typed by hand for the selected dates (`GET /api/forwarding-jobs/clearance-stops`), each with how many of its jobs have
a release no, and SHALL offer "Release no", which opens the release no sheet for that FW job's jobs
(`GET /api/forwarding-jobs/stops/{id}/jobs`, `PUT /api/forwarding-jobs/stops/{id}/release`). The list SHALL be hidden when
it is empty or cannot be loaded.

#### Scenario: Agent saves a release no on a K2 clearance FW job
- **WHEN** the agent opens the Route activities tab on the stop's day and taps "Release no" on FW2611-0004
- **THEN** the sheet lists the FW job's jobs, and saving "REL-77" on a job shows "Release no saved for MY…"
- **AND** the strip then shows that job as released

#### Scenario: No clearance FW job
- **WHEN** the agent has no clearance stop of a hand-typed FW job in the dates, or FW Job Order is switched off
- **THEN** no strip is shown and the RTI stops show as before
