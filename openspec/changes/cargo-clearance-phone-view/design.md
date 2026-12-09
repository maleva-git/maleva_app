## Shape
- The bloc, repository, events, states, saved-plans sheet and update sheet stay. `VesselPlanningWebTab` keeps its
  name and constructor (three callers) and `loadingVesselText` (tested).
- Rules are pure functions in `models/clearance_rules.dart` (no Flutter): vessel groups, port counts, quick day
  ranges, changed-time text, done statuses, the Now position. They mirror the web's `vesselGroups.ts`, `rowPorts.ts`
  and `etaFlags.ts`, and are unit tested.
- `VesselPlanningWebModel` gains `picName` (`PICName`). It reads the Java field as it is.
- `VesselChangesApi.forJobs(saleOrderIds)` reads `POST /api/vessel-changes/for-jobs`; the answer is `EtaCheck` rows.
  The screen calls it after each search and keeps the result in view state; an error leaves the map empty.
- View pieces in `view/clearance/`: top controls, vessel header, job row, job sheet, save bar. The screen is a
  `CustomScrollView`: controls scroll away, then one `SliverMainAxisGroup` per vessel with a `PinnedHeaderSliver`.
- The existing filter panel (`_buildMasterPanel`) is kept as it is and shown only when Filter is open.
- Theme: `AppTheme.light()` for this screen (outdoor reading: light surface, dark text), with `context.mc` tones;
  shared `StatusPill`-style dot + word, `SkeletonList`, `EmptyState`.

## Rules worth stating
- Vessel key: trimmed, upper case, single spaces. Same vessel on both sides of a job = one line.
- Ticks live on the model (`isChecked`), so both lines of a vessel-to-vessel job share one tick.
- Done statuses (dim a vessel when all its jobs are done): contains DELIVERY DONE, ONBOARD DONE, COMPLET, WAITING
  FOR POD or WAITING FOR BILLING. The same list the web's "Hide Onboard Done" names, without Z-CANCEL.
- Now line: only when today is inside the searched days; before the first vessel whose time is at or after now.
- ETA changed is amber; the off vessel is violet, loading blue, as on the web.

## Not built
"Use port time", bulk update, the port-day list. See the proposal.
