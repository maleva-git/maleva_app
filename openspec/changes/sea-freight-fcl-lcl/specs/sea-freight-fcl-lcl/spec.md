## ADDED Requirements

### Requirement: Sea freight card in the app sale order
The app sale order screen SHALL show a "Sea freight" card for sea freight import / export job types and SHALL send
`seaFreight` with the normal SAVE, reading and writing the same Java fields as the web.

#### Scenario: Other job type
- **WHEN** the job type is not sea freight
- **THEN** no card is shown and the save body has no `seaFreight`

#### Scenario: New sea job without a choice
- **WHEN** SAVE is pressed on a new sea freight job without FCL or LCL
- **THEN** the save stops with "Sea freight: choose FCL or LCL."

#### Scenario: Edit an FCL job
- **WHEN** an FCL job is opened
- **THEN** its saved containers are listed and a changed container keeps its id in the save

#### Scenario: Container and BL no. are must
- **WHEN** FCL or LCL is chosen (also LCL) and there is no container or no BL no.
- **THEN** SAVE stops with the message; the BL no. is the job's existing BL Copy field, always shown on sea jobs and marked must
