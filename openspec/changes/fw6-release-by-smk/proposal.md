# fw6-release-by-smk — the release no belongs to the SMK no (owner 2026-11-11)

Status: BUILT 2026-11-11, uncommitted.

Full plan, rule and the three open owner answers: `maleva-backend/openspec/changes/fw6-release-by-smk/proposal.md`.

## This repository
- The API shapes do not change (release no per job row as today); the value now comes from the FW job row, per SMK no.
- Only if the owner answers "SMK no first": show "The office has not typed the SMK no yet" in place of the release no box.
- No backend shape is changed for this screen.
- Built 2026-11-11: `core/rti/rti_api.dart` (`StopJob.smkFirst`, `ReleaseNoRow.smkNo/smkFirst`, `smkFirstText`), `release_no_sheet.dart`, `release_nos_tab.dart` show the message in place of the box. Device test by owner.
