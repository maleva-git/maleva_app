## ADDED Requirements

### Requirement: The sale order form is saved only from a review page

The sale order form SHALL open a full-screen review page from its bottom button ("Check and create" for a new
job, "Check and save" for a saved job) and SHALL save only from that page. The page SHALL show everything entered,
grouped as Customer & job, Route & ports, Dates, Cargo, Items & charges, Forwarding and Addresses, with a banner
that says whether something must be fixed, something should be checked, or everything looks right. Sections the
job type does not use and empty optional rows SHALL be left off.

#### Scenario: Filled job
- **WHEN** a CS user taps "Check and create" on a job with customer, job type, status and one priced item line
- **THEN** the review page shows the job grouped by section with a green banner and a "Save job" button

#### Scenario: Leaving the page
- **WHEN** the user closes the review page or taps "Keep editing"
- **THEN** nothing is saved and the form is as it was

### Requirement: Each marked row jumps to its field

Every row on the review page that must be fixed or should be checked SHALL offer a Fix action. Fix SHALL close the
page, open the form tab that holds the field, scroll the field into view and outline it briefly.

#### Scenario: Fixing a past pickup
- **WHEN** the review page marks the pickup date and the user taps Fix on it
- **THEN** the Address tab opens with the pickup date row in view and outlined

### Requirement: The review page stops what the save would refuse

The review page SHALL show as must-fix, and SHALL replace "Save job" with "Fix first" that jumps to the first such
field, when: the customer, job type or job status is not chosen; the job has no item line; a must-fill box of the
job type is empty on a new job; or a new job has a past date. A past date SHALL mean, as on the web page, a ticked
ETA, ETB or ETD of a vessel side the job type shows, or a ticked pickup or delivery date, whose day is before
today; a time earlier today SHALL be allowed and a saved job SHALL NOT be checked. The form's save SHALL also
refuse a new job with a past date, with a message naming the box and the date.

#### Scenario: Past ETA on a new job
- **WHEN** a new job's loading vessel ETA is ticked with yesterday's date
- **THEN** the review page marks it "Past date: a new job cannot have a date before today" and shows "Fix first"

#### Scenario: Earlier today is allowed
- **WHEN** a new job's pickup date is today at a time already gone
- **THEN** the pickup date is not marked as past

#### Scenario: Old job edited
- **WHEN** a saved job with last month's ETA is reviewed
- **THEN** the ETA is not marked as past and the job can be saved

#### Scenario: No item line
- **WHEN** the job has no item line
- **THEN** Items & charges shows "No item line" as must-fix

### Requirement: The review page warns about values that look wrong

The review page SHALL mark as should-check, without stopping the save: an ETB or ETD before its ETA, a delivery
before the pickup, a warehouse exit before the warehouse entry, a date more than a year ahead, a named vessel with
no port or no ETA, and an item line whose rate or quantity is 0.

#### Scenario: Item with no price
- **WHEN** an item line has quantity 2 and rate 0
- **THEN** the line is marked "No price yet (rate 0)" and the job can still be saved

### Requirement: The review page shows charges usually paid on similar jobs

When the customer and job type are chosen, the review page SHALL ask the shared charges hint endpoint (the one the
web sale order uses) for the job as typed, and SHALL list the charges this customer usually pays on similar jobs
that the job does not have, with the usual rate and how many jobs had it. The list SHALL never stop the save, and
when the endpoint fails or is switched off the list SHALL be left off.

#### Scenario: Usually charged
- **WHEN** the hint answers that SEAL is on 8 of 10 similar jobs and the job has no SEAL line
- **THEN** the review page shows "SEAL · 8/10 jobs" under "Usually also charged" as a warning

#### Scenario: Hint unavailable
- **WHEN** the hint request fails
- **THEN** the review page shows the job without that list and the save is not affected

### Requirement: The review page shows the server job number and what changed

For a new job the review page SHALL say that the job number is given by the server when saved. For a saved job
the review page SHALL mark each row whose value differs from the job as it was opened as changed, with the old value.

#### Scenario: Status changed on edit
- **WHEN** a saved job opened with status BOOKED is changed to DELIVERED and reviewed
- **THEN** the Job status row shows DELIVERED marked changed, with "was BOOKED"

### Requirement: The form shows what is still needed to save

The Job tab SHALL show a "To save" strip with Customer, Job type, Job status and Items, each ticked when filled
and jumping to its field when tapped. A tab SHALL show a red dot when it holds a must-fix field and an orange dot
when it holds a should-check field. The form's Next button SHALL name the next tab.

#### Scenario: Status still missing
- **WHEN** customer and job type are chosen but the status is not
- **THEN** the strip shows Customer and Job type ticked and Job status open, and tapping it scrolls to the status box

### Requirement: The Job tab puts what CS type first and keeps every box named

The Job tab SHALL show one header with the job number (a new job: that the number is given on save), the job date,
the total and the bill type. Below it the order SHALL be Customer, End customer, Job type, Job status, the sea freight
section (when the job type has it), the item lines, then Remarks and DO description. A filled box SHALL keep its name
visible above its value. The tab strip SHALL use short tab names so all tabs fit on a phone screen, and SHALL NOT show
a vessel tab the job type does not use.

#### Scenario: Filled customer box
- **WHEN** a customer is chosen
- **THEN** the box shows "Customer Name" above the customer's name

#### Scenario: Sea freight job
- **WHEN** the job type is SEA FREIGHT IMPORT
- **THEN** the Job status box is shown above the sea freight section

#### Scenario: Transport job
- **WHEN** the job type shows neither the loading vessel nor the off vessel
- **THEN** the tabs are Job, Cargo, Address and FW

### Requirement: Every box of a shown tab is always visible

The form SHALL show every box of a tab the job type uses; no box SHALL be folded or hidden behind a "more" control
(owner 2026-12-05).

#### Scenario: New job, Job tab
- **WHEN** a new job is opened
- **THEN** the Job tab shows End customer and DO description without any extra tap

### Requirement: The tab bar shows each tab's state at a glance

The form's tab bar SHALL show every shown tab at the same width without scrolling, each as an icon over its name,
with the open tab highlighted. Each tab SHALL carry a badge: red when a field there stops the save, orange when a field
there should be checked, a green tick when the tab is filled with nothing marked (the Job tab: customer, job type,
status and at least one item), and none otherwise.

#### Scenario: Job tab still missing the status
- **WHEN** the customer and job type are chosen but the status is not
- **THEN** the Job tab's badge is red

#### Scenario: Six tabs on a small phone
- **WHEN** a vessel-to-vessel job is opened on a 360-point-wide phone
- **THEN** all six tabs are visible with their full names and no tab bar scrolling

### Requirement: Customer, job type and job status are picked without leaving the form

Choosing the customer, job type or job status on the sale order form SHALL open a sheet over the form, not another
page. The sheet SHALL offer a search where words typed in any order all match, SHALL tick the current choice, and SHALL
close on a pick. The customer sheet SHALL open with the keyboard ready and list this session's recent customers first.
The status sheet SHALL show each status's step (done, now, next). When reloading a list fails, the sheet SHALL keep
the list it already had.

#### Scenario: Two words in any order
- **WHEN** the user types "uk nor" in the customer sheet
- **THEN** NORBULK SHIPPING UK LTD is listed and a tap fills the Customer box and closes the sheet

### Requirement: Item lines are added and removed in a few taps, priced like the web

The Job tab SHALL list item lines as cards (name, quantity × rate, GST, amount) with an Add item action. Add item SHALL
open a product search (name or code) and then an item card with the product's sale rate filled in, quantity with
minus and plus controls, the GST %, and the amount (quantity × rate, plus GST %) updated while typing. When a customer
is chosen, the card SHALL show the customer's quoted and usual rates for the product from the shared rate suggestion
endpoint the web uses, each settable with one tap; a failure SHALL leave them off. The card SHALL offer Add item, Add &
next (saves and opens the product search again), Change product, and for a saved line Remove. Tapping a line SHALL
open its card; removing a line SHALL offer Undo.

#### Scenario: Quick add at the customer's usual rate
- **WHEN** the user adds TRANSPORT, taps plus once and taps the 450.00 rate chip
- **THEN** the amount shows 900.00 and Add item adds a line 2 × 450.00 = 900.00

#### Scenario: Removed by mistake
- **WHEN** the user removes a line and taps Undo
- **THEN** the line is back in the same place and the total is as before

### Requirement: The rates suggested and used are logged after a save

For each charge whose item card showed the customer's suggested or quoted rates, the form SHALL record the rates
shown and which one the user tapped (1 to 3 for a suggestion, 4 for the quoted price, none when no chip was tapped),
and after a successful save SHALL send them once to the shared rate log endpoint the web uses. The log SHALL NOT delay
or fail the save. Charges billed as per receipt or with nothing suggested SHALL NOT be logged.

#### Scenario: Usual rate tapped
- **WHEN** the card showed 450.00 and 430.00 with a quoted 440.00, the user tapped 450.00, and the job is saved as job 51234
- **THEN** the log for job 51234 holds that charge with rates 450.00 and 430.00, quoted 440.00 and choice 1

### Requirement: A new sale order is one tap away

The Customer Service home SHALL show a "New sale order" action that opens an empty sale order form, and a "Sale
orders" action that opens the job list. The job list SHALL show a "New sale order" action that is always visible.

#### Scenario: Start a job from home
- **WHEN** a Customer Service user taps "New sale order" on the home screen
- **THEN** the empty sale order form opens

### Requirement: The job list is easy to read on a phone

On a phone the sale order list SHALL show one card per job with its job number, status, customer (and end customer),
vessel with its ETA, pickup date, port and handler, with the DO and invoice actions, and SHALL open the job when the
card is tapped. A search SHALL narrow the loaded jobs by words in any order across job number, customer, vessel,
port, status and handler, showing how many match. Tablets SHALL keep the table.

#### Scenario: Find a job by vessel
- **WHEN** the user types "petra" in the list search
- **THEN** only the jobs on vessel CMA CGM PETRA are listed and the count shows "1 of 3 jobs"

### Requirement: The job list filter is simple and shows what is applied

The sale order list filter SHALL offer date ranges in one tap (Today, This week Monday to Sunday, This month, Last
month) or picked dates; which date the range looks at in words (Job date, ETA of the off vessel, loading vessel or
both, Pickup); My jobs or Everyone; and Handled by, Customer, Status, Clearance, job number and vessels. Customer,
status and employee SHALL be picked in a search sheet over the list. Show jobs SHALL search with the same fields the
list used before; Reset SHALL return to today, job date, my jobs (everyone for an admin) and no other filter. On a
phone the list SHALL show the filters in use as chips; removing a chip SHALL clear that filter and reload.

#### Scenario: This month by ETA
- **WHEN** the user taps This month, Dates are ETA, and Show jobs
- **THEN** the list is searched from the first to the last day of the month by ETA of both vessels, and the chip reads "This month · ETA"

#### Scenario: Remove the customer filter
- **WHEN** the customer chip's x is tapped
- **THEN** the customer filter is cleared and the list reloads
