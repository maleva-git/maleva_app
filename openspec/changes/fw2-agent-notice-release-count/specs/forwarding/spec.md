## ADDED Requirements

### Requirement: The agent of a hand-typed clearance FW job is told
When the office saves a hand-typed K1 / K2 clearance FW job, the system SHALL send a bell and phone push to each agent
of a K clearance stop that is new for him, and the notice SHALL open RTI Activities in the app.

#### Scenario: New FW job
- **WHEN** the office saves FW2611-0005 with a K2 Clearance stop at PGU on 03/11 09:00 for agent Kumar
- **THEN** Kumar gets "FW2611-0005: clearance for you" with "K2 Clearance at PGU, 03/11 09:00"

#### Scenario: Unchanged stop on edit
- **WHEN** the office edits only the remarks of that FW job
- **THEN** nobody is told again

### Requirement: Release no count on the FW jobs list
The FW jobs list SHALL show, per FW job, how many release nos are given out of how many are to give (one per K form leg).

#### Scenario: Missing release no
- **WHEN** an FW job carries 3 K8 legs and the agents gave 2 release nos
- **THEN** the list shows "2 of 3" in amber
