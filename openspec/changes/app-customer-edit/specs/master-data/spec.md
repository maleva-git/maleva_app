## ADDED Requirements

### Requirement: Edit a customer from the app
The app's customer page SHALL offer an Edit button that opens a form with the customer's name, display name, type,
currency, payment terms, payment rating, black list and reason, active, contacts, address lines, city, zipcode,
TIN, SST no, registration no and MSIC code, filled from `GET /api/customers/{id}`. Save SHALL send the full customer
record to `PUT /api/customers/{id}` with only the form's fields changed, so fields the form does not show keep their
stored values. The form SHALL refuse a blank name, a display name over 500 characters and a black list reason over
300 characters, and SHALL show the server's message when the save is refused.

#### Scenario: Change the payment rating
- **WHEN** the admin opens Edit, chooses Good and saves
- **THEN** the customer is saved with rating GOOD and every other stored field unchanged, and the page shows Good

#### Scenario: Use the suggested rating
- **WHEN** the customer has no rating, the suggestion is Average and the admin taps Use it
- **THEN** the rating field becomes Average, and nothing is saved until Save is pressed

#### Scenario: Put a customer on the black list
- **WHEN** the admin ticks Black list, types a reason and saves
- **THEN** the customer is saved black-listed with the reason, and the list shows it in red

#### Scenario: The server refuses
- **WHEN** the save answers with an error
- **THEN** the form stays open with what was typed and shows the server's message
