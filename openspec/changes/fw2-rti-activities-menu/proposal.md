## Why
A person whose main role is not boarding or forwarding agent (admin, sales, transport, ...) but who has the forwarding
agent extra job (`FORWARDINGAGENT`) can do his RTI stops on the server, but the app showed him no RTI Activities tab:
he could reach it only by tapping an RTI stop notice. Owner, 2026-11-02: "Yes, add it".

## What Changes
- The side menu shows **RTI Activities** (above "Report a Problem") for anyone with the forwarding agent job whose
  main role is not 500, 600 or 1400 (those dashboards already have the tab).
- It opens the existing `/rti_activities` page (the same one as the RTI stop notices).
- No backend change: the server already shows and updates only the stops where the person is the agent.

## Impact
- `lib/features/dashboard/work_tabs/work_tabs.dart` (`rtiActivitiesInMenu`), `lib/menu/menulist.dart`.
- Test: `test/features/dashboard/rti_activities_menu_test.dart`.
