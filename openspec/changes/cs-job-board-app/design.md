## Context

Backend contract as built: `maleva-backend/.../module/csboard/dto/CsBoardDtos.java`, `CsBoardController`,
`CsBoardV2Controller`. Web behaviour: `maleva-front-end/src/features/cs-job-board` (`model/sections.ts`,
`rowFilters.ts`, `viewConfig.ts`, `jobActions.ts`, `columns.ts`).

## Decisions

- **Same endpoints, Java fields.** `CsBoardApi` reads `ApiResponse.Data1`; models (`CsRow`, `CsBoard`, `CsField`,
  `CsSavedView`, `CsTodo`, `CsTimelineEntry`) use the Java component names and treat missing v2 parts as v2 off.
  Dates are read as ISO text or Jackson arrays. Follow-up / due dates are sent as `yyyy-MM-dd` ("" clears, absent =
  unchanged); board date-times as `yyyy-MM-dd HH:mm` (what `BoardField.dateTime` accepts).
- **Ported logic, one file.** `cs_board_logic.dart` mirrors the web model files so a row lands in the same section on
  both: own group first (by name), then OVERDUE, TODAY, Today delivery, Today's vessel, TOMORROW ... COMPLETED.
- **Saved views.** The config JSON is written in the web's shape (all keys); the phone keeps the open view's columns
  (or null) so saving on the phone does not change the web columns. On a card, the view's `x:<id>` columns decide which
  extra fields show.
- **Access.** The server decides. A 403 on a write marks the tab "View only" and hides New enquiry; to-dos of a
  colleague are asked for and left out on 403.
- **Cards over a grid.** The phone shows the short default set (design §4.4) in a card; every other column is on the
  detail page.

## Risks

- Device behaviour (keyboard, pickers, long lists) is checked by the owner on a phone.
