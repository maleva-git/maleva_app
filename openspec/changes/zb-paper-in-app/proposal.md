# ZB paper in the app

## Why
The ZB paper ("INVOICE AND PACKING LIST") is only on the web sale order page. The owner (2026-11-24) asked for it in
the app too, with the same port address rule (West Port / North Port).

## What changes
- A "ZB paper" button on a saved job in the app's sale order form. It opens a sheet that:
  - checks the job (`GET /api/sale-orders/{id}/zb-paper/check`) and lists what is missing (stops the print) and
    what to check (does not stop it);
  - shows what the paper takes from the job: invoice no, date, packages, weight, value, and Maleva's address for
    the job's port with the port name ("WEST PORT" / "NORTH PORT") under it;
  - lets the user type the paper fields (consignor name and address, declared value, currency, rate, description,
    and packages / weight when the server can store them) and saves them
    (`PUT /api/sale-orders/{id}/zb-paper/fields`);
  - opens the PDF (`GET /api/sale-orders/{id}/zb-paper.pdf`) once nothing is missing and the changes are saved.
- The same rules as the web window (`features/zb-paper/model/zbPaperForm.ts`): a foreign currency needs its rate;
  Print is off while something is missing or a change is not saved.

## Backend
None. The app uses the shared Java endpoints as they are (the web's), read as they answer. They already refuse a
driver token; the sale order form is an office screen.

## Not in this change
- No new check rules in the app: every rule (missing, warnings, address by port) stays on the server.
