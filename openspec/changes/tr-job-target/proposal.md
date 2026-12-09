## Why

Owner 2026-11-12: the sales team's TR job target (10 a day, 70 a week, 300 a month) is shown on a web page from one
shared Java API (`maleva-backend` change `tr-job-target`, `GET /api/tr-job-targets`). Owner: "add this in the app also".
No .NET source (new feature); the API is not reshaped for the app.

## What Changes

- New screen **TR Job Target**: one week at a time (week before / after, This week), cards for today, this week, this
  month and this year ("40 still needed · 14 a day for 3 days", "20 already planned · 20 more to find"), the last
  weeks strip, one row per day (target, "pick N" on a coming day when the month is behind, short / over / more to
  find). A tap on a day lists its TR jobs with their plan. Pull to refresh. Read only: the targets are set on the web.
- CEO screen Quick Access: new button **TR Job Target** after Booking Less.
- Transport dashboard: new last tab **TR Target** (the same screen without its own app bar); the other tabs keep
  their places.
- `TrJobTargetApi` reads the Java `ApiResponse` `Data1` as it is.

## Impact

`lib/features/tr_job_target/` (new), `lib/features/auth/auth_injection.dart`,
`lib/features/dashboard/ceo_dashboard/view/ceo_go_to.dart`,
`lib/features/dashboard/transport_dashboard/view/` (tab + controller length 10); tests.
