# License Master in the app (HR home)

## Why
The owner (2026-11-30) asked for the same "License Master" button on the app's HR home as on the web HR
dashboard (`/dashboard/hr`, `/dashboard/hradmin`), opening the company licences page.

## What changes
- HR home (`lib/features/hr_home/hr_home_page.dart`, role 800): a "License Master" card under More.
- New screen `LicenseMasterPage` (same page as the web's `/LicenseMaster`):
  - the company's licences and agreements with date, expiry and category; red once expired, grey with an
    "Inactive" chip when turned off; counts of all and expired;
  - search (name contains), category (All / LICENSE / AGREEMENT), expiry date range;
  - Add licence (Date, Licence name, Expiry date, Category), Edit (plus the Active switch), Delete after a confirm.
- `LicenseMasterApi` + `LicenseRecord` (`lib/core/fleet/license_master_api.dart`) read the Java `LicenseRow`
  fields as they are (`id, lDate, licenseName, expiryDate, category, active`).

## Backend
None. The app uses the shared Java endpoints the web page uses, as they answer:
`GET/POST /api/license-master/rows`, `DELETE /api/license-master/rows/{id}` (maleva-backend change
`license-master-page`, ported from .NET `LicenseMasterController` / `SP_LicenseMaster`). Employee tokens only;
company from the sign-in; the server checks the fields.

## Not in this change
- The licence files (attachments, folder `LicenseMaster`) stay on the web page.
- Excel export stays on the web page.
