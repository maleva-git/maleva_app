## Context

`CustomerWriter.update` sets every column from the DTO (a missing field is saved empty; a null password clears the
password; `blacklisted` null keeps the stored tick). The web form always sends the full record. Jackson accepts
property names case-insensitively (`JacksonConfig`), and `GET /api/customers/{id}` answers the full `CustomerDto`.
The update evicts the `customers` cache.

## Decisions

- **Round trip the whole record**: GET the customer as a JSON map, overwrite only the form's keys (matched without
  case, so `oEmail` replaces `oemail`), PUT the map back. Fields the app does not show are sent back exactly as read.
- **Company**: `companyRefId` comes from the record read (the server checks the row belongs to that company).
- **Lists**: currency from `GET /api/symbol-masters/select/company/{id}` (wrapper `{success, data}`), payment terms
  from `GET /api/payment-terms-master/company/{id}` (bare list); both read tolerantly. A current value not in the
  list is kept as an extra option so it is never lost.
- **Not on the form**: state and country (the web checks state against the Malaysian list), QNE, bank, e-invoice,
  opening balance, login; these stay on the web.
- **Who**: the same users who get the admin dashboard; the server has the same rule as for the web.
- After a save the customer page reloads the list and shows the saved customer's row.

## Risks

- A web user saving the same customer at the same moment: last save wins, as on the web today.
