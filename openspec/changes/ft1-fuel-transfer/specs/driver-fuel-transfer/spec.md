## ADDED Requirements

### Requirement: Driver records a fuel transfer
The driver Fuel tab SHALL offer a Fuel transfer form that posts to `POST /api/fuel-transfers` with the driver's own
truck as From, a different vehicle as To, a port, litres above 0 and at most 1000, and the person who did it.

#### Scenario: Forklift with a usual port
- **WHEN** the driver picks a forklift whose `homePort` is WESTPORT and no port is chosen yet
- **THEN** the port becomes WESTPORT

#### Scenario: No truck on the driver's record
- **WHEN** the lookups answer `myTruckId` null
- **THEN** the form says "No truck assigned, ask the office" and Save is disabled

#### Scenario: Office update not run
- **WHEN** the lookups answer `ready` false
- **THEN** the form says "Fuel transfers can be saved once the office runs the update (ft-01)." and Save is disabled

### Requirement: Driver sees and deletes his transfers
The Fuel tab SHALL list the month's transfers newest first and SHALL delete one only after the driver confirms.

#### Scenario: Delete
- **WHEN** the driver confirms the delete of a transfer
- **THEN** the app calls `DELETE /api/fuel-transfers/{id}` and reloads the list
