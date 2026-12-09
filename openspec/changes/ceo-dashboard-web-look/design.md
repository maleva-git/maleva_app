## Context

Web reference: `maleva-front-end/src/features/dashboard/superadmin/pages/SuperAdminDashboard.tsx` (command bar,
background), `components/center-panel/ReportHeader.tsx` (tab buttons, CEO theme and badge, chevrons),
`features/ceo-dashboard/components/SectionCard.tsx`, `SegmentTabs.tsx`, `SaleOrdersPanel.tsx` (period buttons).

## Decisions

- **CEO-only widgets.** `AccentPanel` is shared with the Admin Overview, so the CEO screen gets its own `CeoPanel`
  with the same inputs; the Admin dashboard is not touched.
- **Tailwind colours by value** in `CeoLook` (slate 50–900, indigo-800, amber 100–950) so the app matches the web
  exactly without changing the app-wide tokens.
- **Tab bar stays a Flutter `TabBar`** (swipe, `TabController`, key `ceo_tab_bar` for tests) with no indicator; each
  tab draws its own web-style button from the controller index.
- **Phone layout kept.** The web's three columns (pickups | reports | vessels) are not copied: the owner removed
  pickups and vessel planning from the app CEO screen on 2026-10-19.

## Risks

- Text in the cards is now dark on white; checked at 390 pt wide in the screenshots and by the existing overflow
  tests (360, 390, tablet). Device check by the owner.

## Charts

- `ceo_charts.dart`: `CeoTrendChart` (line + gradient), `CeoMonthBars` (web `YearSide` bars), `CeoDonut` (web
  `ExpenseDonut`, with legend), `CeoAgeingChart`, `CeoVersusBars`; `fl_chart` 0.66 (already a dependency).
- The Overview `MonthChart` stays for the Admin dashboard; the CEO screen uses `CeoMonthBars`.
- Colours are the web's `CATEGORY_COLORS` / `OTHER_COLOR` and receivable / payable ramps.
