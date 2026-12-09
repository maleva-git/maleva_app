## ADDED Requirements

### Requirement: Every employee raises and follows purchase requests in the app
Every signed-in employee SHALL open "Purchase Requests" from the side menu, see their own requests with status, and
send a new request with item rows, purpose and optional documents (photo or PDF). A driver sign-in SHALL NOT see the tile.

#### Scenario: Send a request
- **WHEN** an employee fills one item "Safety net", quantity 1, RM 150, a reason, and taps Send request
- **THEN** the request is sent in one call and the list shows it as "Waiting approval"

#### Scenario: Add the bill
- **WHEN** the employee opens their approved request and taps "I bought it - add the bill" without a photo
- **THEN** nothing is sent and they are told to add the bill or receipt (photo or PDF)

#### Scenario: Bill as a PDF
- **WHEN** the employee taps PDF, picks `invoice.pdf` from the phone and sends the real amount
- **THEN** the PDF is sent as the bill and the request becomes "Bill added - to close"

### Requirement: The app offers only what the server allows
Approve, Reject, Close and Send back SHALL appear only when the detail answers `canReview` / `canClose`; the
All requests switch only when `/me` answers `canSeeAll`.

#### Scenario: Procurement sign-in
- **WHEN** a role 1900 employee signs in
- **THEN** the app opens Purchase Requests on All requests

### Requirement: A purchase request notice opens the page
A bell notice or push of kind `PURCHASE_REQUEST` SHALL open the Purchase Requests page.

#### Scenario: Tap the push
- **WHEN** the requester taps "Approved: PRF-000012 - you can buy it now"
- **THEN** the Purchase Requests page opens
