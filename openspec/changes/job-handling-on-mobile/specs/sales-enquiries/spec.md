## ADDED Requirements

### Requirement: A saved job shows its history and who handles it
The Sales Order form SHALL offer HISTORY for a saved job, listing the entries of `GET /api/sale-orders/{id}/history`
(status changes with names, other changes, cancel reason, holds) with who, when and the screen, and SHALL show
"Handled by NAME" from `GET /api/sale-orders/{id}/handled-by`; when the answer has `canChange` the person MAY move the
job to another person from `GET /api/customers/handler-people` with `PUT /api/sale-orders/{id}/handled-by`.

#### Scenario: Leader moves a job
- **WHEN** a team leader taps "Handled by SHALINI" and picks ANNA
- **THEN** the app sends `{employeeId}` and shows "ANNA now handles this job"

### Requirement: A cancelled job is asked for a reason
After a job is saved with a cancelled status, the app SHALL ask for a reason when `GET /api/sale-orders/{id}/cancel-reason`
says cancelled with no code; "Later" SHALL close it without saving.

#### Scenario: Reason that needs a note
- **WHEN** the person picks Other and leaves the note empty
- **THEN** Save reason stays disabled

### Requirement: CS Workload and the Handled By filter
The app SHALL show CS Workload from `GET /api/sale-orders/workload` to roles 100, 200 and 300, and the Sales Order list
SHALL show a Handled By column and filter sending `HandledById`.

#### Scenario: Not set up yet
- **WHEN** the workload answer has `ready` false
- **THEN** the page says the owner runs hb-01 first
