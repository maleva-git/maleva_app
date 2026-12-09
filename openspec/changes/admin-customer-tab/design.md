## Context

The web customer list (changes customer-job-summary, customer-payment-summary, customer-pay-speed-status) gets every
fact on each row of `POST /api/customers/select`; the Edit Customer boxes use `/job-summary` and `/payment-summary`.
The controller answers the `agentcompany` wrapper `{success, data}` (read with `MasterResponse`). The company comes
from the sign-in on the server; the app sends `AppPreferences.getComid` as the cross-check, as the web does.

## Decisions

- **Same APIs as the web, no backend change** (owner rule 1, 2). The list asks for all rows at once
  (`startIndex -1, pageCount 2000`, as the web) and filters on the phone: a company has a few hundred customers.
- **Fields read as Jackson writes them**: Lombok names like `cNumberDisplay` / `sName` may arrive lower-cased, so the
  model reads with `JsonRead.field` (case-free).
- **Read only** in this change: the customer form has ~60 fields and QNE / TIN checks; editing stays on the web.
- **Rules kept with the web**: status labels NEW / ACTIVE / SLEEPING / LOST / NONE, days-to-pay colours green ≤35,
  amber ≤60, red slower (same numbers as `CustomerPaymentRatings`). Money is never summed across currencies.
- **State**: a small Cubit per screen (`CustomerListCubit`, `CustomerDetailCubit`); the API class is registered in
  get_it next to the other customer API.

## Risks

- A big company list is loaded in one call; the same as the web today.
