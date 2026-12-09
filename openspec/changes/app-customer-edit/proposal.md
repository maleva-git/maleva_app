## Why

The owner wants to edit a customer from the app (2026-11-06), on the customer page of the admin Customer tab
(change `admin-customer-tab`, which was read only).

## What Changes

- An **Edit** button on the customer page opens an edit form; Save updates the customer and the page and list
  show the new values.
- Fields: customer name, display name, customer type (MY / TR / MY + TR), currency, payment terms, payment rating
  (with the suggested rating and a "Use it" button), black list tick and reason, active; mobile, e-mail, owner and
  other contact (name, phone, e-mail); address lines, city, zipcode; TIN, SST no, registration no, MSIC code.
- Saved through the shared Java `PUT /api/customers/{id}` the web uses (rule 1). The Java update replaces every
  field, so the app loads the full customer (`GET /api/customers/{id}`), changes only the fields on the form and
  sends the whole record back: nothing the app does not show (QNE codes, bank, e-invoice, state, country, opening
  balance, login) is cleared.
- Same checks as the web: name required, display name at most 500 characters, black list reason at most 300.
- No backend change, no SQL. Adding a new customer stays on the web.

## Capabilities

### Modified Capabilities
- `master-data`: the app's customer page can edit the customer.

## Impact

- `lib/core/lookups/customer_api.dart`: get, update, currencies, payment terms.
- New `lib/features/customer_master/customer_edit_form.dart` (form model) and `customer_edit_page.dart`.
- `customer_detail_page.dart`: Edit button, refresh after save; `customer_master_tab.dart`: reload after save.
