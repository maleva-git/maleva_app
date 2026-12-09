## ADDED Requirements

### Requirement: Customer tab on the admin dashboard
The admin dashboard SHALL show a Customer tab, before IR Report, to every user who gets the admin dashboard. The tab
SHALL list the signed-in company's customers from the shared Java `POST /api/customers/select`, read as the API
answers it, with a search over name, display name, company code and account code, and filter chips All, Active,
Sleeping, Lost, To pay and Black list.

#### Scenario: Admin opens the Customer tab
- **WHEN** an admin opens the Customer tab
- **THEN** each customer shows its name, code, status, jobs this year and in total, what is still to pay and the days to pay

#### Scenario: Filter to customers who still owe
- **WHEN** the admin taps the To pay chip
- **THEN** only customers with something still to pay in any currency are listed, biggest first

#### Scenario: The list cannot be loaded
- **WHEN** the server refuses or cannot be reached
- **THEN** the tab shows the server's message and a Retry button

### Requirement: Read-only customer page
Tapping a customer SHALL open a read-only page with the customer's status, the Job details from
`GET /api/customers/{id}/job-summary`, the Payments from `GET /api/customers/{id}/payment-summary`, the black-list
mark and reason, and the contact and tax details from the list row. Amounts SHALL be shown per currency and never
added across currencies. The page SHALL NOT change the customer.

#### Scenario: Customer with unpaid invoices
- **WHEN** the admin opens a customer that still owes RM 1,650
- **THEN** the Payments box shows RM 1,650.00 still to pay, the oldest unpaid date and the last payment date and amount

#### Scenario: A box cannot be loaded
- **WHEN** the job summary call fails
- **THEN** that box shows the message with a Retry button and the rest of the page still shows
