## ADDED Requirements

### Requirement: Stock in needs a photo
The app SHALL keep Save disabled until a job is picked, where stored is typed and a photo is taken or chosen, and SHALL
send the save as one multipart call to `POST /api/warehouse-stock` with the photo as an image.

#### Scenario: No photo
- **WHEN** the user picked a job and typed where stored but has no photo
- **THEN** Save is disabled and the form says "Take a photo of the cargo."

#### Scenario: Saved
- **WHEN** the server saves the item
- **THEN** the app shows the running number the server gave and offers "Show label"

### Requirement: Set-up answers in plain words
The app SHALL tell the user that SQL ws1-01 must be run first when the server says the feature is not set up, and SHALL
show any other server message as sent.

#### Scenario: SQL not run
- **WHEN** the server answers "Warehouse Stock In is not set up yet: run db/warehouse/ws1-01-warehouse-stock.sql first."
- **THEN** the screen says Warehouse Stock In is not set up on the server yet and ws1-01 must be run first

### Requirement: Who sees it
The side menu SHALL show Warehouse Stock In only to roles 100, 200, 300, 400, 500, 600 and 700 and never to a driver.

#### Scenario: HR
- **WHEN** a role 800 user opens the side menu
- **THEN** Warehouse Stock In is not listed

### Requirement: Warehouse home for role 700
After sign-in or session restore, the app SHALL open the warehouse dashboard for a role 700 user who is not in driver
mode, with a **Stock in** button that opens Warehouse Stock In on the Stock in tab and a **Stored cargo** button that
opens it on the Stored tab. Every other role SHALL keep its dashboard.

#### Scenario: Warehouse sign-in
- **WHEN** a role 700 user signs in
- **THEN** the warehouse dashboard opens, not the unauthorized page

#### Scenario: Stored cargo
- **WHEN** the user taps Stored cargo
- **THEN** Warehouse Stock In opens on the Stored tab

### Requirement: Stock out of stored cargo
The app SHALL take pieces out of a stored item with `POST /api/warehouse-stock/{id}/out` (multipart: `pieces` empty for
all left, `reason` one of LOADED_SHIP, DELIVERED_TRUCK, RETURNED, DISPOSED, `shipOrTruck`, `outAt` empty for now or
`yyyy-MM-ddTHH:mm` Malaysia time, `note`, optional `photo` as an image), SHALL refuse on the phone a part count outside
1..pieces left and a missing reason with the server's words, and after a save SHALL refresh the label view and the
Stored list and show the server's message.

#### Scenario: Part too big
- **WHEN** an item has 2 of 5 pieces left and the user asks for Part 3
- **THEN** the page says "Only 2 of 5 pieces are left. You cannot take out 3." and nothing is sent

#### Scenario: Saved
- **WHEN** the server saves the stock out
- **THEN** the page closes, the item shows its new status and history, and "Stock out saved. WR-2026-0001: 2 of 5 left." is shown

### Requirement: Stored filter and status
The Stored tab SHALL send the filter as `status` (IN_STORE by default, PART_OUT, OUT, ALL) and SHALL show a status chip
on each row (In store, Part out "2 of 5 left", Out) with Stock out only on rows that are not out.

#### Scenario: Out filter
- **WHEN** the user taps Out
- **THEN** the list is read with `status=OUT`

### Requirement: Undo only when the server allows
The label view SHALL show Undo on an out only when the server sends `canUndo` true, SHALL ask for a reason and SHALL not
send the undo without one (`POST /api/warehouse-stock/outs/{outId}/undo` `{"reason": "..."}`). Undone outs stay in the
history with "Undone" and the reason.

#### Scenario: Locked out
- **WHEN** an out has `canUndo` false
- **THEN** no Undo button is shown for it

#### Scenario: No reason
- **WHEN** the user taps Undo stock out with an empty reason
- **THEN** the dialog says "Type why this stock out is undone." and nothing is sent

### Requirement: Stock out set-up answer in plain words
The app SHALL tell the user that SQL ws1-02 must be run first when the server answers "Stock out is not set up yet: run
db/warehouse/ws1-02-stock-out.sql first.".

#### Scenario: ws1-02 not run
- **WHEN** a stock out or undo gets that answer
- **THEN** the screen says stock out is not set up on the server yet and ws1-02 must be run first
