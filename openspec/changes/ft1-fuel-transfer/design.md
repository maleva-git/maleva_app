## Design
- Data: `FuelTransferApi` (Dio of `JavaApiClient`, `JavaResponse` unwrapping as `FuelEntryApi`) with `lookups()`,
  `list(from, to)`, `save(body)`, `delete(id)`. Models `FuelTransferLookups`, `FuelTransferVehicle`,
  `FuelTransferPerson`, `FuelTransferRow`, `FuelTransferList` keep the Java names. `fuelTransferBody` builds the
  `SaveRequest` (`at` as `YYYY-MM-DDTHH:mm:ss` local); a person sends `doneByEmployeeId` or `doneByDriverId`, never both.
- Rules in the pure `fuelTransferProblem` (tested); the server checks again (own truck, litres, person).
- State: `FuelTransferCubit` (lists read once, month rows reloaded after save / delete / month change / pull to refresh).
- View: `driver_fuel_transfer.dart` (`DriverFuelTransferSection`, `DriverFuelTransferForm`), Premium look as the fuel
  form; pickers are the app's `SearchablePickerField`; messages via `toastMsg`.
