## Context
The web rules are in `maleva-front-end/src/features/quoted-prices/utils/trFill.ts` and `hooks/useTrQuoteFill.ts`; the
server picks the quotation line (`QuoteRules.forTruck`, `QuotedPriceService.trFill`). The app copies the screen rules
only; the price is always the server's.

## Decisions
- **Where the logic lives:** the sale order bloc. It watches its own states; when the request key (bill type,
  customer, job type, symbol, port, origin, destination, quantity text, weight) changes it sends `TrQuoteAsk`, which
  waits `trQuoteDelay` (700 ms) and drops answers for an older key (counter).
- **Quantity text:** the app has Quantity and Truck Size as two fields; it sends `"<quantity> / <truck size>"`. The
  server takes the first truck size it finds, so the Quantity field ("2X40FT") wins, as on the web.
- **Symbol:** the loaded job's `symbolId`; 0 for a new job (the server then does not filter by currency).
- **Line shape:** a filled line is built like the Add button's line (`_buildProduct`): GST inside Amount, tax amount 0;
  product code and name from the shared product list (`selectProducts`).
- **Auto vs Use:** `editId == 0` fills by itself; a saved job only shows "Use" (opening an old job never changes it).
- **Failure:** a failed call is logged and shows nothing; the form never waits on it. No API registered (tests, old
  builds) → nothing asked.
