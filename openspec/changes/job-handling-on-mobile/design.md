## Decisions
- One API class, models with the Java field names (`saleOrderId`, `handledByName`, `eventType`, ...). The list row keeps
  the .NET-shaped `HandledByName` the shared search returns.
- The web's words are copied into pure Dart helpers (`job_handling_models.dart`) and tested: event labels, field
  labels, ISO time → dd/MM/yyyy HH:mm, source words, cancel rules (`noteRequired`), workload ordering (waiting last,
  most days first).
- The cancel question is asked only when the status name contains CANCEL and the server says `cancelled` with no code;
  it never blocks the save (asked after it). The History sheet can add the reason later.
- Who may change Handled by and open the workload is decided by the server (`canChange`, 403); the app only hides the
  menu tile for other roles.
- Phones use the same grid as tablets in the Sales Order list (the old phone card is unused), so the column is added
  there only.

## Not in this change
Stuck-job bell, bulk move of a leaver's jobs, workload on the dashboards (menu only).
