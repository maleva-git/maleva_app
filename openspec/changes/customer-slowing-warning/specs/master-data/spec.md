## ADDED Requirements

### Requirement: Customers booking less screen
The app SHALL show the customers from the shared `GET /api/customer-slowing` answer, most jobs missing first, with a
filter by level, and SHALL open this screen from the CEO Quick Access "Booking Less" button and from a `CUSTOMER_SLOWING`
notice or push.

#### Scenario: Filter by level
- **WHEN** the answer has one HIGH and one LOW customer and the user taps "LOW (1)"
- **THEN** only the LOW customer is shown

#### Scenario: The Monday notice
- **WHEN** the user taps a `CUSTOMER_SLOWING` push
- **THEN** the Customers Booking Less screen opens
