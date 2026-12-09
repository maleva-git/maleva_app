## ADDED Requirements

### Requirement: One release no per K form leg
When a job carries the stop's K form on more than one forwarding leg, the system SHALL list one row per such leg on the
stop, SHALL save a release no to the chosen leg, and SHALL refuse COMPLETED on a K clearance stop while any of those
legs has no release no. FW job fill and the job-screen lock SHALL cover every leg of the line's form.

#### Scenario: Job with two K8 legs on one truck
- **WHEN** job MY001 has K8 on legs 1 and 3, leg 1 has release no R1 and leg 3 none, and the agent sets the K8 clearance stop to COMPLETED
- **THEN** the stop stays pending with "no release no for MY001 (leg 3)" until he gives that release no

### Requirement: Release no on every forwarding stop, done waits at the last customs step
The app SHALL show the jobs on the truck and the Release no button on every seal, break seal and K clearance stop card.
COMPLETED SHALL wait for the release nos on a K clearance stop (every job), and on a break-seal stop when the RTI has no
K clearance stop (the K8 legs only); a seal stop SHALL never wait. `GET /api/forwarding-flow/stops/{id}/release-check`
SHALL say whether the stop waits and what is missing.

#### Scenario: Seal and break seal only
- **WHEN** an RTI has only Seal and Break seal stops and job MY001 (K8) has no release no
- **THEN** the agent can type it from the Break seal card, and COMPLETED on that card is refused until he does

#### Scenario: RTI with a K8 Clearance stop
- **WHEN** the RTI also has a K8 Clearance stop
- **THEN** the Break seal stop is marked done without waiting, and the K8 Clearance stop waits for the release nos
