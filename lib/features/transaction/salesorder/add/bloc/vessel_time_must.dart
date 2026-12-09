import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';

// Must-fill boxes of a job (change job-type-must-fill, owner 2026-12-03; the same rule as the web page).
// The Super Admin ticks "Must fill" per job type on the web (Master > JobType Fields); the app reads the tick from
// the job type's rows (`mandatory` of the shared select-all-data). Nothing is decided by the job type's name.
// A box is checked only when the job type shows it, it is ticked must-fill and the person may fill it (the page's
// field permission). It is checked on every save, new job and update (owner 2026-12-05).

/// The must-fill box names of the job type, cleaned: `{'O PORT', 'L ETA'}`.
Set<String> mustFillNames(Iterable<({String name, int mandatory})> rows) => {
      for (final r in rows)
        if (r.mandatory == 1) r.name.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase(),
    };

/// A must-fill box the job still misses: the form's box id (to jump to it), its tab and the message.
class MissingBox {
  const MissingBox(this.fieldId, this.tabIndex, this.message);
  final String fieldId;
  final int tabIndex;
  final String message;
}

/// The message for the first must-fill box the job still misses; null when it may be saved.
String? missingMustFill(SalesOrderAddLoaded s, Set<String> must) {
  final all = missingMustFillAll(s, must);
  return all.isEmpty ? null : all.first.message;
}

/// Every must-fill box the job still misses, in screen order (the review page lists them all).
List<MissingBox> missingMustFillAll(SalesOrderAddLoaded s, Set<String> must) {
  // checked on every save, new job and update (owner 2026-12-05)
  if (must.isEmpty) return const [];
  final fp = s.fieldPermission;
  // (box name, shown and may be filled, filled, message, box id, tab) in screen order; Off ETB / ETD follow the
  // Loading permission keys on the page (chkLETB, chkLETD), so they do here.
  final boxes = [
    ('LOAD VESSEL NAME', s.visibleLoadingVessel && fp['txtLoadingVessel'] == true, s.txtLoadingVessel.trim().isNotEmpty,
        'Please enter Loading Vessel name', 'txt_loadingvessel', 2),
    ('L PORT', s.visibleLPort && fp['txtLPort'] == true, s.txtLPort.trim().isNotEmpty, 'Please select Loading Port (L Port)',
        'search_l_port', 2),
    ('L ETA', s.visibleLETA && fp['chkLETA'] == true, s.checkBoxValueLETA, 'Please enter Loading Vessel ETA', 'dtpLETAdate', 2),
    ('L ETB', s.visibleLETB && fp['chkLETB'] == true, s.checkBoxValueLETB, 'Please enter Loading Vessel ETB', 'dtpLETBdate', 2),
    ('L ETD', s.visibleLETD && fp['chkLETD'] == true, s.checkBoxValueLETD, 'Please enter Loading Vessel ETD', 'dtpLETDdate', 2),
    ('OFF VESSEL NAME', s.visibleOffVessel && fp['txtOffVessel'] == true, s.txtOffVessel.trim().isNotEmpty,
        'Please enter Off Vessel name', 'txt_offvessel', 3),
    ('O PORT', s.visibleOPort && fp['txtOPort'] == true, s.txtOPort.trim().isNotEmpty, 'Please select Off Port (O Port)',
        'search_o_port', 3),
    ('O ETA', s.visibleOETA && fp['chkOETA'] == true, s.checkBoxValueOETA, 'Please enter Off Vessel ETA', 'dtpOETAdate', 3),
    ('O ETB', s.visibleOETB && fp['chkLETB'] == true, s.checkBoxValueOETB, 'Please enter Off Vessel ETB', 'dtpOETBdate', 3),
    ('O ETD', s.visibleOETD && fp['chkLETD'] == true, s.checkBoxValueOETD, 'Please enter Off Vessel ETD', 'dtpOETDdate', 3),
  ];
  return [
    for (final (name, canFill, filled, message, id, tab) in boxes)
      if (must.contains(name) && canFill && !filled) MissingBox(id, tab, message),
  ];
}
