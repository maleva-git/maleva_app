## Decisions

- **Same API, same words as the web.** The models read the Java `Summary` fields (`days`, `week`, `month`, `year`,
  `lastWeeks`) and the text helpers (`catchUpText`, `plannedText`, `dayGoal`, `dayResult`) are the web's, so the two
  screens say the same thing for the same answer. The counting rule lives only on the server.
- **One week at a time** on the phone; no free From / To and no bar chart (the day rows show the same numbers).
- **Read only.** The targets box stays on the web (Super Admin and Admin); the app shows a line saying so.
- **Today card** is shown only when today is among the asked days (the API gives today's count only as a day row).
- **Access** is the server's (roles 100, 200, 300, 1000). The button is on the CEO Quick Access and the screen is the Transport dashboard's last tab; a role the
  server refuses sees the server's message on the screen.
- No notice, no push, no route path (nothing opens it from outside yet).
- **In sale order, not planned** (owner 2026-11-12): a day row shows the server's `booked` number and "more to find"
  takes it off, as on the web; the day's job list marks those jobs "Not planned yet".
- **Shipments** (owner 2026-11-13): the server counts a job's shipments; the day's list shows "· shipment N" for N > 1.
  The app's own Planning save sends no shipment number, so the server keeps what the web planner typed.
