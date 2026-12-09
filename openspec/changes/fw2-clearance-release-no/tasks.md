## Tasks
- [x] 1 `RtiApi` FW clearance calls + `FwClearanceStop` model.
- [x] 2 `ReleaseNoSheet` `fwJob` flag.
- [x] 3 `FwClearanceStrip` on the Route activities tab.
- [x] 4 Tests: `test/features/forwarding_agent/release_no_test.dart` (+2); `flutter analyze` on the changed files clean
      (one older info in forwarding_agent_dashboard_ui.dart, not touched); `flutter test test/features/forwarding_agent` 4 pass.
- [ ] 5 Owner: device test after the backend is deployed (FORWARDING_JOB_ENABLED on, SQL fw2-01/02/03 run): a K2 FW job
      typed by hand with this agent on a K2 Clearance stop shows in the strip; Release no saves; the job's forwarding leg
      shows it on the web.
