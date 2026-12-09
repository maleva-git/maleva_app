## ADDED Requirements

### Requirement: The sales order form asks Berth or Boat per side

The sales order form SHALL show a Berth or Boat choice (BERTH, BOAT) on the Loading Vessel section and
on the Off Vessel section. A Boat Name choice (MALEVA, AGENT) SHALL show on a side only while that
side's choice is BOAT. Editing an order SHALL show the stored values from `loadBy`, `boatName`,
`offLoadBy` and `offBoatName`; an order with a stored boat name and no stored choice SHALL show BOAT
for that side. The save body SHALL carry `loadBy`, `offLoadBy`, `boatName` and `offBoatName`, and a side
whose choice is not BOAT SHALL be saved with an empty boat name.

#### Scenario: Vessel to vessel, one side by boat
- **WHEN** the loading side is set to BOAT with Boat Name AGENT and the off vessel side is set to BERTH
- **THEN** the save body carries `loadBy` BOAT, `boatName` AGENT, `offLoadBy` BERTH and an empty `offBoatName`

#### Scenario: Berth hides the boat name
- **WHEN** a side shows Boat Name MALEVA and its choice is changed to BERTH
- **THEN** that side's Boat Name is hidden and saved empty

#### Scenario: Order saved before the choice existed
- **WHEN** an order with `boatName` MALEVA and no `loadBy` is opened
- **THEN** the loading side shows BOAT and Boat Name MALEVA

### Requirement: Maleva's boat adds the boarding charge without touching other lines

Setting a side to BOAT SHALL NOT add any item line. When the user sets the loading side Boat Name to
MALEVA, the form SHALL add the product with code `BOARD` at rate 54 unless a line already has it. When the user
sets the loading side Boat Name to anything else, or changes the loading side away from BOAT, the form
SHALL remove the `BOARD` line and no other line. Opening an order SHALL NOT add, change or remove any
item line. When the product is not in the product list the form SHALL say so and add nothing.

#### Scenario: Boat alone adds nothing
- **WHEN** an order has a PTW line and the user sets the loading side to BOAT
- **THEN** the item lines are unchanged

#### Scenario: Maleva on an order with items
- **WHEN** an order has a PTW line and the loading side Boat Name is set to MALEVA
- **THEN** a BOARDING CHARGES line at 54 is added after the PTW line and the PTW line is unchanged

#### Scenario: Maleva then agent
- **WHEN** the loading side Boat Name is set to MALEVA and then to AGENT
- **THEN** the BOARDING CHARGES line is added at 54 and then removed, and every other line is unchanged

#### Scenario: Opening a saved order
- **WHEN** an order saved with `boatName` MALEVA is opened
- **THEN** its item lines are exactly the saved ones

### Requirement: Changing the job type clears the job status

When the user chooses another job type on the sales order form, the form SHALL clear the Job Status,
because each job type has its own status list. Opening an order SHALL keep its stored status.

#### Scenario: Job type changed
- **WHEN** an order shows status DROP DONE and the user picks another job type
- **THEN** the Job Status field is empty

### Requirement: The status picker shows the job's steps

When opened from the sales order form, the status picker SHALL list the job type's statuses in the
order the server returns them and SHALL mark each one as a step of the job: passed steps with a tick,
the order's current status with "Now", the one after it with "Next", and later ones with their step
number. Z-CANCEL and TBA SHALL NOT be counted as steps and SHALL show "not a step". An order in TBA
SHALL show the first step as Next with nothing ticked; an order in Z-CANCEL SHALL show nothing ticked
and no Next. Search SHALL filter the list without changing the step numbers. Other screens that open
the picker SHALL see it as before.

#### Scenario: Job at drop done
- **WHEN** the job type's list is ASSIGNED, PICK UP DONE, DROP DONE, AT WAREHOUSE, Z-CANCEL and the order is at DROP DONE
- **THEN** ASSIGNED and PICK UP DONE show a tick, DROP DONE shows Now, AT WAREHOUSE shows Next as step 4, and Z-CANCEL shows "not a step"

#### Scenario: Cancelled job
- **WHEN** the order's status is Z-CANCEL
- **THEN** no status is ticked and none shows Next

### Requirement: Seal fields and job type names follow the web

The forwarding cards' Seal By and B.Seal By fields SHALL show only when the job type ticks `SEAL BY` /
`BREAK SEAL BY`, or when the field already holds a value. The form SHALL treat `GENARAL CARGO` and
`GENERAL CARGO` as the same job type, and Update Air Freight SHALL accept the air freight job types in
both spellings (`AIR FRIEGHT …`, `AIR FREIGHT …`).

#### Scenario: Job type without the seal ticks
- **WHEN** the job type does not tick SEAL BY and the order has no seal officer
- **THEN** the forwarding card shows no Seal By field

#### Scenario: Job type renamed to the correct spelling
- **WHEN** the job type master is corrected to AIR FREIGHT IMPORT
- **THEN** Update Air Freight still accepts a job of that type
