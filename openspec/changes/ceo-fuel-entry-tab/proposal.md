## Why

The CEO wants fuel on the CEO screen in a clear way (owner, 2026-11-19): for every truck, what the driver entered
in the app, what Petron billed and what the GPS saw, in litres and RM, and the difference. Web:
`maleva-front-end/openspec/changes/ceo-fuel-entry-button`.

## What Changes

- `ceo_dashboard_page.dart`: a "Fuel" tab after Driver Salary, in the Super Admin group (widens the owner's
  2026-10-19 "no other admin tabs" rule by this one tab).
- `data/ceo_fuel_compare.dart`: `FuelFill` reads the shared Java `/api/fuel-entries` row as it is (`aliter` /
  `aAmount` = driver, `pliter` / `pAmount` = Petron, `gliter` / `gAmount` = GPS); `FuelCompare` adds them per
  truck with Petron − Driver and Petron − GPS. A difference counts only the fills where both figures are entered,
  so a missing Petron or GPS figure is never shown as a loss. Biggest Petron-over-GPS amount first.
- `view/ceo_fuel_compare_tab.dart`: the CEO period bar, an "All trucks" card, one card per truck (tap = its fills).
  Red = Petron billed more, green = less. Read only.
- `_Loader` in `ceo_super_reports_tabs.dart` is now public `CeoLoader` (reused).
- No backend change, no SQL: the CEO is role 100 and already reads `/api/fuel-entries`.
- Tests: `ceo_fuel_compare_test.dart`, `ceo_tabs_test.dart` (tab list).
