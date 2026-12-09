## 1. API
- [x] 1.1 `QuotedPricesApi.trFill` + models read as Java sends them; registered in `auth_injection.dart`

## 2. Form
- [x] 2.1 Rules `tr_quote_fill.dart` (request, fill action, apply, undo, note text) = the web's
- [x] 2.2 Bloc: watch the request key, `TrQuoteAsk` / `TrQuoteUndo` / `TrQuoteUse` / `TrQuoteAddExtra`; state `trQuote`
- [x] 2.3 Note card under the items (Undo, Use, extras)

## 2b. Accuracy (2026-11-24)
- [x] 2b.1 Read `source` (QUOTATION / JOBS), `jobs`, `billedRate`, `billedJobs`; send `saleOrderId`
- [x] 2b.2 Note: "Filled from the last 2 jobs (…)", and "were billed 1,500.00, not the quoted 1,400.00" with Use

## 2c. Accuracy log (2026-11-24)
- [x] 2c.1 After a save, `POST /api/quoted-prices/tr-fill/log` with what the fill gave and what CS did (AUTO / USE /
      USE_BILLED / UNDONE / SHOWN); not awaited, a failure is only logged

## 2d. Accuracy card (2026-11-24)
- [x] 2d.1 `TrFillAccuracyCard` on the Sale Orders tab (CEO + Super Admin), under Jobs by status: the shared
      `GET /api/quoted-prices/tr-fill/report`, month arrows; hidden before cc-04 (test `tr_fill_accuracy_card_test.dart`)

## 3. Checks
- [x] 3.1 `sale_order_tr_fill_test.dart` (rules, bloc, note) — 12 pass; transaction tests 75 pass; analyze no errors
- [ ] 3.2 Device test by the owner (new TR job customer 47 KLIA → PTP "3 TONNER"; saved job Use; Undo)
