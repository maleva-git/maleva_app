## ADDED Requirements

### Requirement: Month jobs by status in the app
The CEO Sale Orders tab and the Super Admin SO tab SHALL show the month's jobs by status, by employee and by customer
from `GET /api/dashboard/month-jobs`, with the jobs behind each, following the screen's invoice filter.

#### Scenario: Tap a status
- **WHEN** the CEO taps WAITING FOR BILLING
- **THEN** the Employees, Customers and Jobs lists show only jobs in that status, without a new request
