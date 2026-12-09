- `lib/features/berth_alarm/berth_alarm_api.dart`: API + models (Java fields).
- `lib/features/berth_alarm/push_route.dart`: type → route; local payload `VESSEL_BERTH_ALARM|/vessel_berth_alarm/12`.
- `lib/features/berth_alarm/berth_alarm_page.dart`: the ring screen.
- Wired in `routeForPush` / `routeForPayload` / `routeForNotice`, `LocalNotificationService` (channel, details,
  payload), `main.dart` onMessage (opens the screen), router, DI.
- Limit: when the app is closed the phone shows Firebase's notice on the alarm channel (30-second tone); Android's
  full-screen "call-like" screen needs a data-only push and a native permission, not done.
