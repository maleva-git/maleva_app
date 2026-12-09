# Driver app "My Truck" tab

## Why
Owner 2026-11-30: drivers see the papers of their assigned truck (Roadtax MY, Roadtax SG, Puspakom, Insurance, APAD, SID; not
Bond), and of its trailer (Truck Number B: Roadtax MY, Roadtax SG, Puspakom), uploaded by the office on the web
Truck Master.

## What changes
- Driver dashboard: new 3rd tab "My Truck" (Today, Fuel, My Truck, Safety, Maintenance, Truck License, Salary,
  Driver Leave).
- The tab reads the driver's truck from `/api/master-reports/trucks/rows` (server answers only the truck on the
  driver's record: id, number, expiry dates) and each paper's files from `/api/attachments`
  (`TruckMaster/<truck>/<RoadTaxMY|RoadTaxSG|Puspakom|Insurance|APAD|SID|RoadTaxMYB|RoadTaxSGB|PuspakomB>`), Java fields read
  as they are. A "Trailer papers" section shows when the truck has a Truck Number B, a trailer date or a trailer file.
- Each paper: expiry date with Expired / days left / Valid chip, files to open in the phone's viewer or share.
  Read only. No truck assigned: a clear message.

## Backend
maleva-backend change `driver-truck-papers`: GET `/api/attachments` opened to driver tokens, kept to their own
truck's five papers (access only, no shape change). Deploy the backend first.

## Added 2026-12-01: the driver's own papers
- The 3rd tab is renamed "My Papers". At its top, "My papers": IC, License (expiry from the driver record), GDL
  (expiry), Roadtax, Geran — files from `DriverMaster/<own driver id>/<IC|License|GDL|RoadTax|Geran>`, uploaded on the
  web Driver Master. The driver record comes from `/api/master-reports/drivers/rows` (server answers only the driver).
- Loaded apart from the truck, so a driver with no truck still sees their own papers.
- Backend: the same change opens `DriverMaster/<own id>` papers to the driver token.
