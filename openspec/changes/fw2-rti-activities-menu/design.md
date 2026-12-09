## Decision
A menu entry instead of a new tab on every dashboard: one place, no change to the eleven dashboards, and it reuses
`RtiActivitiesPage` (its own `RtiActivitiesBloc`). The rule is a pure function so it is tested without the drawer.
The jobs come from the saved session (`WorkJobs.current()`); with an older backend (no jobs) only role 1400 counts as a
forwarding agent, and that role already has the tab, so nothing changes there.
