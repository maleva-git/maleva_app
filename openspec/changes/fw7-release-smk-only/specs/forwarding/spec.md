## ADDED Requirements

### Requirement: Exit Update release no follows the SMK no
The Forwarding Exit Update screen SHALL show and save the release no of the picked SMK no through
`/api/forwarding-jobs/releases/by-smk`, and SHALL NOT send `forwardingExitRef`, `forwardingExitRef2` or
`forwardingExitRef3` to `PUT /api/sale-orders/{id}/forwarding`.

#### Scenario: Picked SMK no
- **WHEN** the user picks an SMK no whose job leg still holds another release no
- **THEN** the screen shows the release no given for the picked SMK no (empty when none)

#### Scenario: Save
- **WHEN** the user changes the release no and saves
- **THEN** the officers go to the job and only that release no goes to `PUT /api/forwarding-jobs/releases/by-smk`

#### Scenario: Removing a release no
- **WHEN** the user empties a release no that was given and saves
- **THEN** nothing is saved and the screen says to ask the office to correct it on the job
