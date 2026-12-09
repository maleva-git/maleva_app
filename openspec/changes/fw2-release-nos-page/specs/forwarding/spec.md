## ADDED Requirements

### Requirement: Release nos per FW job for the agent
The system SHALL give the forwarding agent one page listing, per FW job number in a date range, the jobs on it with
their release no, SHALL let him type and save a missing release no on the row, and SHALL show only his own stops.

#### Scenario: Release nos left for later
- **WHEN** the agent did not give the release nos of FW2611-0005 (3 K8 jobs) on 02/11 and opens Release no on 05/11
- **THEN** Pending shows FW2611-0005 · SP 7151 · 02/11, "0 of 3", with each job and a box to type its release no

#### Scenario: All given
- **WHEN** he saves the last release no of that FW job
- **THEN** the card leaves Pending and shows under Given as "3 of 3 ✓", and the job's Forwarding tab shows the release no
