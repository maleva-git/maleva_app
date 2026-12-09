## Why
Owner 2026-11-06: drivers hand in the lorry's safety equipment (form F-ICOP-01, 13 items) from the app: per item a photo,
units and serial number when it has one; once submitted it cannot be changed. Backend: maleva-backend change
`se1-safety-equipment-handover` (shared `/api/safety-equipment`, no .NET source).

## What Changes
- Driver dashboard: new tab **Safety** after Fuel (7 tabs): NEW FORM, my forms with status (Waiting for check /
  Confirmed / Please send again + Maintenance's reason), a sent form read only.
- Form: every item with photo (camera or gallery, 70 % quality, 1600 px), units (0–999, 0 = none), S/N optional; the six
  declarations of the paper form + "I agree"; a last "cannot be changed" confirm; one multipart call.
- `core/safety/safety_equipment_api.dart` reads the Java fields as they are; registered in `auth_injection.dart`.
- EN / BM from the Today tab's language choice.
