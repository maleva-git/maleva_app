# Clearance Date on the sale order (app)

See `maleva-backend/openspec/changes/sale-order-clearance-date`. App part: a "Clearance Date" row with a date
picker above AWB NO in the sale order form, shown when the job type ticks CLEARANCE DATE (or the job already holds
a date); a small X clears it. Read from the Java field `clearanceDate`, sent as `clearanceDate` ("yyyy-MM-dd",
"" clears). No backend change for the app.
