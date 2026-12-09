## ADDED Requirements

### Requirement: A K clearance stop is completed only with every release no
When the forwarding agent sets a K1 / K2 / K3 / K8 Clearance stop to COMPLETED, the app SHALL first make sure every job
on the stop's RTI has a release no, opening the Release no sheet when one is missing, and SHALL set the stop COMPLETED
only when none is missing. The server SHALL refuse COMPLETED on such a stop while a release no is missing.

#### Scenario: Release no missing
- **WHEN** the agent sets a K2 Clearance stop to COMPLETED and job MY002 has no release no
- **THEN** the Release no sheet opens, and if he closes it without saving, the stop stays PENDING with "Not done yet: no release no for MY002"

#### Scenario: Release nos given
- **WHEN** every job on the stop has a release no
- **THEN** the stop is set to COMPLETED at once
