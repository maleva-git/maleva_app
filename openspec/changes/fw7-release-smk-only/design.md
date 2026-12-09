# fw7-release-smk-only: design

- `RtiApi.releaseBySmk` / `saveReleaseBySmk` + `SmkRelease` model, Java field names read as they are.
- `FWBreakSealRepository.releaseOf` / `saveRelease` wrap them; `updateForwarding` stays for officers.
- `FWBreakSealBloc` remembers the release no each slot had when its SMK no was picked (`_releaseAtPick`) and saves only
  a changed, non-empty one, after the officers. The existing checks (one SMK no, one exit ref per save) stay.
- Errors from the server (SMK no on no job / two jobs) show as sent.
