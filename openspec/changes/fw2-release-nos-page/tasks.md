## 1. Build
- [x] 1.1 Backend release-nos endpoint + pure tests (rules, bound SQL)
- [x] 1.2 App ReleaseNosCubit + Release no tab / page, models in rti_api.dart, tests
- [x] 1.3 Tab on forwarding agent + boarding dashboards, menu entry for other roles
- [ ] 1.4 Owner device test: leave release nos empty, open Release no, give them, see the card move to Given

## SMK search (owner 2026-11-30)

- [x] Release no tab: "Search SMK no or job no" box under From / To; filters the rows (letters and digits only, any case); while searching both Pending and Given are read
- [x] SMK no not in the list for these dates: "Find this SMK no" reads `GET /api/forwarding-jobs/releases/by-smk` (shared fw7 API, no backend change) and shows job, form, leg, release no and a box to save it (`PUT .../by-smk`)
- [x] Fix: the FW job card threw while painting (rounded corners on a border with a coloured left edge) — corners now from a clip
- [x] Tests: `test/features/forwarding_agent/release_nos_search_test.dart` (filter, cubit find + save, widget)
- [ ] Owner: build the app and try it on a phone with an agent sign-in
