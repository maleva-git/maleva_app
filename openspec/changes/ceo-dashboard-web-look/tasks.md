## 1. Look

- [x] 1.1 `ceo_look.dart`: web colours, page background, `CeoPanel`, `CeoBadge`
- [x] 1.2 Page: background, Quick Access command bar, web tab buttons with CEO badge and ‹ ›
- [x] 1.3 `CeoHero`, `CeoSelectCard`, `StatTile`, `CeoChips` in the web style
- [x] 1.4 CEO tabs use `CeoPanel` instead of `AccentPanel`

## 2. Charts

- [x] 2.1 Chart widgets in `ceo_charts.dart`
- [x] 2.2 Sale Orders / Invoices: web 12-month bars in the top card, top-five donut, 12 months view as the web (figures, month table, bars)
- [x] 2.3 Expenses donut and PO 12-month bars; Cash by-age chart; Money Received days, versus bars, method donut

- [x] 2.4 Tablet: bars sized to the screen, amounts on bars, running month marked, four figures in a row

## 3. Checks

- [x] 3.1 `flutter analyze` (CEO, payable, dashboard tests): no issues
- [x] 3.2 `flutter test test/features/dashboard`: 252 passed
- [x] 3.3 Screenshots `test/visual/shots/ceo_sale_orders.png`, `ceo_sale_orders_year.png`, `ceo_sale_orders_tablet.png`, `ceo_sale_orders_year_tablet.png`, `ceo_cash.png`, `ceo_received.png`
- [ ] 3.4 Owner checks on a phone

## 4. Quick Access: Customer Master (owner 2026-11-06)

- [x] 4.1 Add a "Customer Master" button (first in the row, owner) opening the read-only Customer Master list (`CustomerMasterTab`, same Java `/api/customers` as the Admin Customer tab); no backend change, no SQL
- [x] 4.2 Update the Quick Access tests for the sixth button
