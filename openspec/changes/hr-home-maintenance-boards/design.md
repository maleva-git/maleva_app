## Decisions
- Same API and window as the web (10 / 5 days), so the phone and web counts always agree. The server decides severity.
- Grouping per record follows the web's `groupByEntity` (worst colour, soonest day first); pure and tested.
- HR keeps the admin tabs through "All HR tabs" rather than copying them into the new home (nothing lost, no duplication).
- Colours: red = expired or within 5 days, yellow = within 10 days, as the web legend says.
