# fw7-release-smk-only: Forwarding Exit Update gives the release no by SMK no (owner 2026-11-18)

## Why
Owner: "one SMK no, one job, one release no", in the app too. The Forwarding Exit Update (break seal) screen read the
release no from the job leg and wrote it on the job (`PUT /api/sale-orders/{id}/forwarding`), bypassing the SMK rule.
It also sent "" for the other legs, which cleared their release nos.

## What changes
- The screen reads the release no of the picked SMK no from the shared `GET /api/forwarding-jobs/releases/by-smk`.
- Save sends only the break-seal officers to `PUT /api/sale-orders/{id}/forwarding` (no `forwardingExitRef*`). A
  changed release no goes to `PUT /api/forwarding-jobs/releases/by-smk`.
- A release no cannot be removed on this screen (the office corrects it on the job). Changing the SMK no text clears
  the release no until an SMK no is picked again.
- The backend API is shared, built in maleva-backend change fw7-release-smk-only. No backend reshaping for the app.
