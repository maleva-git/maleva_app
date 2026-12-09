## Why

The owner wants the app's CEO dashboard to look like the web CEO dashboard (2026-11-06, "whole look, like web").
The tabs and numbers were already the web's; the look was the app's own (coloured gradient cards, one blue tab
track), so the two screens did not feel like one product.

## What Changes

- Page background: the web's soft indigo → slate → emerald gradient.
- Command bar: a white rounded card with "✦ QUICK ACCESS" and the quick buttons (web `SuperAdminQuickAccess`).
- Report tabs as the web `ReportHeader`: one rounded button per tab; the CEO tabs active in the dark slate/indigo
  gradient with an amber icon and a "CEO" badge; Forwarding amber, Performance violet, Driver Salary indigo when
  active; ‹ › buttons go to the tab before / after.
- Cards as the web `SectionCard`: white, slate border, soft shadow, a thin colour bar beside the title, slate text
  (`CeoPanel` replaces the Overview `AccentPanel` on the CEO screen only).
- The top number card (`CeoHero`), the period cards (`CeoSelectCard`, as the web period buttons with a ring when
  chosen) and the number tiles (`StatTile`) are white instead of filled colour.
- Option chips (`CeoChips`) as the web `SegmentTabs`: a grey track, the chosen option white.
- **Charts (owner 2026-11-06, "graph like that, good looking design")**, web style (slate axis labels, dark
  tooltip on tap, rounded bars, soft gradient areas, web chart colours):
  - Sale Orders / Invoices: the top card shows the last 12 months as the web's green bars (`YearSide.tsx`);
    By employee / By customer show a donut of the top five (rest as "Others"), a slice opens its list.
  - "12 months" is the web `SaleOrderYear.tsx` exactly (owner 2026-11-06, "same like the web"): the four figures
    (12-month revenue, Orders / Invoices, Peak month, Avg / job), the month table (month, count, amount, a thin
    bar against the peak; a month opens its customers), "Customers, 12 months", then the green bars (a bar opens
    that month's customers, "Peak RM …" under it).
  - Tablet (owner 2026-11-06, "in the tab that is not good"): the 12-month bars size to the screen (about half
    of each month's width, taller on a tablet), each bar carries its amount on top, the running month is lighter
    and marked "so far" (it is not a whole month), a tapped month shows its name, amount and count above the
    chart; the four 12-month figures sit in one row on a tablet, as on the web's wide screen.
  - The first version's trend line and "vs last month" were dropped: the running month is partial, so the change
    against a whole month read as a fall (e.g. −96.7% on 6 Nov).
  - Expenses: the category donut in the web style; the PO "12 months" as web bars.
  - Cash: a "By age" chart, receivable (blue) and payable (orange) side by side per age; the ageing bars use the
    web blue / orange ramps.
  - Money Received: a day-by-day trend line and these days against the same days before in the top card; a donut
    of how the money came in (a slice narrows "Who paid", as a row tap does).
  All chart data comes from the answers the screen already asks for (the 12-month lists, `/received` days); the
  top card's trend asks the 12-month list once when the tab opens.
- Look only: same tabs, numbers, taps, lists, APIs. No backend change, no SQL.

`skip_specs: true`: no requirement changes (what is shown and what a tap does stay the same); only colours, shapes
and spacing change.

## Impact

- New `lib/features/dashboard/ceo_dashboard/view/ceo_look.dart` (colours, background, `CeoPanel`, `CeoBadge`).
- Changed: `ceo_dashboard_page.dart`, `ceo_tab_kit.dart`, `ceo_widgets.dart`, `ceo_go_to.dart`, and the tab files
  that used `AccentPanel` (`ceo_doc_tab`, `ceo_received_tab`, `ceo_report_tabs`, `ceo_spend_flow`,
  `ceo_super_reports_tabs`, `ceo_sections`).
- The payable desk's spend tab reuses the CEO expense pieces, so it gets the same white cards.
- The Admin / Super Admin dashboards keep their look (`overview_widgets.dart` unchanged).
- New `test/visual/ceo_screens_test.dart` (screenshots, runs only with `SHOTS=1`).
