# Fuel receipt price check (removed)

## History
- 2026-11-19: the fuel entry save refused a receipt whose amount ÷ litres was outside a price range
  (first RM 2.00–4.00, then RM 2.00–7.00) or over 500 litres, to catch 120000 typed for 1200.00.
- 2026-11-23: removed on the owner's word. It stopped real receipts in the app and on the web.

## What is left
- No block anywhere: server, app and web save any litres and amount above 0, as before 2026-11-19.
- App and web show what was typed under the Amount box ("RM 1,500.00 · RM 4.72 per litre"). It is a
  read-back only and stops nothing.
- No table, column, stored procedure or API change.
