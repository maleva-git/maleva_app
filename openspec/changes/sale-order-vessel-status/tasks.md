- [x] 1. `boat_or_berth.dart`: `kVesselStatuses`
- [x] 2. State (`loadVesselStatus`, `offVesselStatus`), event `VesselStatusSelected`, bloc handler, load from the order
- [x] 3. Save body sends both fields
- [x] 4. Form: switch above Berth or Boat in both vessel sections
- [x] 5. Tests: save body (fields + key list); `flutter analyze` on the changed files
- [ ] 6. Owner: device test after the SQL script and the backend deploy - pick, save, reopen, on both sides

## Cargo Clearance tab (owner 2026-11-24: "add this in the app also")

- [x] 7. Model reads `LVesselStatus`, `OVesselStatus` from `/api/vessel-plannings/search` as they are
- [x] 8. Job row and job sheet show the Vessel Status of the vessel shown; `CopyName`: a tap on a vessel name
      (vessel heading, job sheet) copies the name alone
- [x] 9. Update sheet: L / O Vessel Status dropdowns (None clears); `SaleOrderApi.vesselUpdate` sends
      `loadVesselStatus`, `offVesselStatus` only when given (other callers keep the job's value)
- [x] 10. Tests: clearance widgets (status, copy), sale order API; `flutter analyze`
- [ ] 11. Owner: device test - status on the row, tap to copy, change from Update job
