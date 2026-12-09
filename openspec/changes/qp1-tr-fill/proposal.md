## Why
Owner 2026-11-24: "add the TR fill to the phone app". On the web, a TR job's TRANSPORTATION line is filled from the
customer's quotation by truck size (backend change `qp1-quoted-prices`, `POST /api/quoted-prices/tr-fill`, built
2026-11-23). The app's sale order form should do the same with the same shared API.

## What Changes
- New `QuotedPricesApi.trFill` (shared Java `POST /api/quoted-prices/tr-fill`, read as Java sends it: `enabled`,
  `fill`, `extras`). No backend change, no mobile-only endpoint.
- Sale order form, Bill Type TR: when the customer, origin/destination and quantity, truck size or weight are typed,
  the quotation is asked (700 ms after the last change). A new job fills the transport line (empty line, or the line is
  added); a saved job only offers "Use". A rate CS typed is never changed. A filled rate follows a later truck or
  route change. Undo puts it back. The route's other quoted lines (seal, pass paper) are offered with one tap.
- Note card under the items (shown even while the item list is folded).
- Switch: the server's `TR_QUOTE_FILL_ENABLED` / `QUOTED_PRICES_ENABLED` (on by default); off → no note.

## Impact
- `lib/core/quoted_prices/quoted_prices_api.dart` (new), `lib/features/auth/auth_injection.dart`.
- `salesorder/add/bloc`: `tr_quote_fill.dart` (new), bloc, event, state (`trQuote`, not in the save body).
- `salesorder/add/view`: `tr_quote_note.dart` (new), `salesorderadd_tab.dart`.
- Test `test/features/transaction/sale_order_tr_fill_test.dart`.
