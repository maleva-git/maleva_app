## ADDED Requirements

### Requirement: Driver sends the safety equipment form
The driver app SHALL show every safety equipment item with a photo, units and serial number field, SHALL refuse to send
until every item has units, every item with units above 0 has a photo and "I agree" is ticked, and SHALL warn that a sent
form cannot be changed.

#### Scenario: Missing photo
- **WHEN** the driver types 5 cones without a photo and taps SUBMIT
- **THEN** the app shows "Kon Keselamatan: take a photo." and sends nothing

### Requirement: Sent forms are read only
The app SHALL list the driver's sent forms with their status and SHALL show a sent form without any edit control.

#### Scenario: Redo
- **WHEN** Maintenance asked to redo a form
- **THEN** the form shows "Please send again" with the reason, and the driver uses NEW FORM
