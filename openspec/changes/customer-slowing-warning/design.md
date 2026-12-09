## Decisions

- Reads the Java answer directly (rule 2): `{IsSuccess, Data1}` through `JavaResponse.data`; fields as Java names them
  (`normalPerMonth`, `last3MonthsPerMonth`, `missingPerMonth`, `jobTypeDropped`, `handledByName`, ...).
- The server decides who may see it (roles 100, 200, 300, 1000); a refusal shows the server's message.
- The screen lives under `customer_master/slowing/` next to the Customer tab it belongs to; the CEO button and the
  notice route open it. No cubit: one read and a level filter in the screen state.
- Not tappable to Edit Customer in v1 (the app's customer page needs the full list row); the web page links there.
