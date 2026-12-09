## ADDED Requirements

### Requirement: TR transport line from the quotation
The app's sale order form SHALL, on a Bill Type TR job, ask the shared `POST /api/quoted-prices/tr-fill` for the
customer's quoted transport line by truck size on the job's route, and SHALL never change a rate CS typed.

#### Scenario: New TR job
- **WHEN** CS types customer 47, origin KLIA, destination PTP and Quantity "3 TONNER / 2 PKG" on a new job
- **THEN** the TRANSPORTATION line is added (or the empty one filled) at 1 × 1,300.00 and the note says
  "Filled from quotation QT0111/2026 · KLIA TO PTP · 3 TON: TRANSPORTATION 1 × 1,300.00. Check and save the job." with Undo

#### Scenario: Truck changed
- **WHEN** the line still has the rate this screen filled and CS changes the quantity to "2X40FT"
- **THEN** the line follows the quotation's 40 FT rate and 2 trucks

#### Scenario: CS's own rate
- **WHEN** the transport line already has a rate CS typed
- **THEN** it is kept and the note offers "Use 1,300.00"

#### Scenario: Saved job
- **WHEN** a saved TR job is opened
- **THEN** nothing is filled by itself; the note shows the quoted price with "Use"

#### Scenario: Other quoted lines
- **WHEN** the quotation has other priced lines on the route (seal at PTP)
- **THEN** they are offered as "+ SEAL AT PTP 100.00" and added only on a tap

#### Scenario: Switched off or failed
- **WHEN** the server answers `enabled: false` or the call fails
- **THEN** no note is shown and the form works as before
