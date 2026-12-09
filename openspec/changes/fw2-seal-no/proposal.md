## Why
Owner (2026-11-02, fw2): K8 = transit under customs seal. The seal no was typed only on the FW job header by the office,
so nobody could prove the seal on the truck at the break was the one put on at the start.

## What Changes
- Affected capability: `forwarding` (forwarding agent dashboard, Route activities tab stop card). New behavior.
- Seal, Break seal and Seal-and-break stop cards get a "Seal no" button (next to "Release no").
- Seal stop: the agent types the customs seal no (`PUT /api/forwarding-flow/stops/{id}/seal {sealNo}`).
- Break seal stop: the agent sees the seal no(s) typed at the RTI's seal stops and taps "Matches", or "Different" and types
  what he sees (`PUT /api/forwarding-flow/stops/{id}/seal-check {matches, sealNo}`). `GET …/seal` loads the sheet.
- The web FW job page shows the result (seal check card; a different seal is flagged). Shared Java API, own stops only.

## Scope / exclusions
No change to Release no, the morning alarm, or other stops. Backend: maleva-backend openspec `fw2-forwarding-one-flow`
(StopSealService, table RtiStopSeal, SQL fw2-04). New Java, no .NET source.
