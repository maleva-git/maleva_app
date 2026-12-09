## Context

The app's sale order form (`salesorder/add/view/salesorderadd_tab.dart`) has six named tabs since 2026-12-04
(Job · Cargo · Loading vessel · Off vessel · Address · Forwarding), a Back/Next bar and a "Check and save" button
that opened a bottom sheet built from `save_review.dart`. Saving goes through the shared Java sale order API
(`SaleOrderApi.save`: `POST /api/sale-orders/save`, `PUT /api/sale-orders/{id}`), as on the web.

The web page (`maleva-front-end/src/features/sale-order/`) shows the whole job in one window, refuses past dates
on a new job (`model/saleOrder.pastDates.ts`) and shows the charges hint (`charges-check/ChargesHintBox`,
`POST /api/charges-check/hint`, no role limit on the controller, read only) and "no price yet" lines
(`unpricedRows`).

## Screen flow (shown to the owner)

```
 Form (tabs as today)                     Review before save (full page)
┌──────────────────────────────┐        ┌──────────────────────────────────┐
│ Job | Cargo | Loading ● | …  │        │ ← Check the new job               │
├──────────────────────────────┤        │ ┌──────────────────────────────┐ │
│ To save:                     │        │ │ ⛔ 1 to fix · ⚠ 2 to check    │ │
│ ✓Customer ✓Job type ○Status  │  ───►  │ └──────────────────────────────┘ │
│ ✓Items                       │ Check  │ MY-new · DAIKIN · IMPORT · NEW    │
│ [Customer……………] [Job type…]  │  and   │ Customer & job                    │
│ …                            │ create │  Customer   DAIKIN                │
├──────────────────────────────┤        │  Job no     Given when saved      │
│ ‹  Next: Cargo ›  [Check and │        │ Dates                             │
│                    create]   │        │  L ETA 03 Dec 09:00 ⛔ Past  [Fix]│
└──────────────────────────────┘        │  Pickup 06 Dec 08:00              │
            ▲                           │ Items & charges                   │
            │  Fix: open tab, scroll,   │  TRANSPORT  2 × 450 = 900         │
            └── outline the field ◄──── │  SEAL       1 × 0   ⚠ No price    │
                                        │  Usually also charged: GATE 8/10  │
                                        ├──────────────────────────────────┤
                                        │ [Keep editing]   [Fix first]/[Save]│
                                        └──────────────────────────────────┘
```

## Goals / Non-Goals

**Goals:** check everything on one page; jump to the exact field; the app stops what the web stops; no backend change.

**Non-Goals:** changing the tab layout the owner chose on 2026-12-04 (steps vs one long page was settled then:
tabs for entry, one page for checking); adding charges from the hint (the web adds a line at the usual rate; the
app's line dialog needs product, quantity and tax, so Fix opens the items instead); contact way, handled by and the
address book picker on the form (follow-ups).

## Decisions

1. **Review rules stay pure Dart** (`save_review.dart`): `buildSaveReview(state, now:, mustFill:, original:)`
   returns sections of rows; each row carries the field id of its box (the form's existing `uniqueId` /
   `dateKey`, e.g. `search_customer`, `dtpLETAdate`) and its tab. Unit-tested without widgets.
2. **Field anchors** in the form: `_searchField`, `_editField`, `_dateCheckRow`, the vessel name field and the
   address cards wrap their box in a `GlobalKey`-ed anchor keyed by that id. Fix animates to the tab, waits for the
   frame, calls `Scrollable.ensureVisible` and outlines the anchor for 2 s. An id with no anchor just opens the tab.
3. **Levels:** `missing` = stop (the save would refuse it, or the web refuses it), `warning` = check. The old
   "needed to save" note test is replaced by an explicit `blocks` flag on the row.
4. **Past dates = web rule**, `pastDateProblems(state, today)` in `save_date_checks.dart`-style pure file
   `past_dates.dart`; used by the review (stop) and by the bloc's save (second guard, the web's message text).
5. **Must-fill:** `missingMustFillAll` returns every missing box (field id + message); the old
   `missingMustFill` returns its first, so the bloc is unchanged.
6. **Charges hint:** `ChargesHintApi.hint(request)` in `lib/core/charges_check/`, models read the Java `Hint`
   record as sent (`enabled`, `comparedJobs`, `comparedLabel`, `missing[] {itemId,name,jobsWith,jobs,rate,rateMin,
   rateMax,varies,qty}`). The request is built like the web's `hintRequestOf` (port = L port else O port, origin,
   destination, loading vessel, sale date, item ids, weight, symbolId from the loaded master). Fetched once when the
   review page opens; errors are swallowed (logged) and the box is hidden.
7. **Changed marks:** the form keeps the first loaded state of a saved job; the review compares row values by field
   id with a review built from that state.
8. **Full page, not a sheet:** pushed with `Navigator.push` and returns a `ReviewChoice` (`ReviewSave` or
   `ReviewFix(tab, fieldId)`), so the form keeps doing the save (sea freight checks, PTP question) as today.

## Risks / Trade-offs

- The past-date stop is new for app users: a job typed late (pickup yesterday) can no longer be created from the
  app, as on the web. → Same rule as the web; the message names the box.
- `ensureVisible` needs the tab built: the jump waits one frame after the tab animation; worst case the tab opens
  without scrolling.
- The charges hint adds one request per review; the web debounces per keystroke, so one per review is lighter.

## Migration Plan

App release only. Nothing to run on the server.

## Open Questions

- None blocking. Follow-ups for the owner: show the customer's contact way and the job's handled-by on the review
  page; the address book picker (ab1) in the app.
