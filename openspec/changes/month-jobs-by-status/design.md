## Decisions
- Groupings are pure functions (`month_jobs_models.dart`), tested; the card never asks the server again to switch.
- Fixed colour per kind of status (billing amber, assigned blue, warehouse violet, complete green, cancel red …) so a
  status looks the same everywhere.
- Lists show 8 people / 20 jobs first, "Show all" for the rest, to keep the tab light on a phone.
