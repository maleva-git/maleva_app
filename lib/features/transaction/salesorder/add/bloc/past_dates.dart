import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';

// The web's past-date block (maleva-front-end sale-order/model/saleOrder.pastDates.ts, owner 2026-11-12), the same
// rule in the app (change sale-order-review-before-save): a NEW job may not have a ticked ETA, ETB or ETD of a vessel
// side the job type shows, or a ticked pickup or delivery date, whose DAY is before today. A time earlier today is
// allowed. A saved job is never checked, or an old job could not be edited any more. Pure Dart.

class PastDateProblem {
  const PastDateProblem({required this.fieldId, required this.label, required this.day, required this.tabIndex});

  /// The form's date box (`dtpLETAdate`), used to jump to it.
  final String fieldId;

  /// `Loading ETA`, as the web names it.
  final String label;
  final DateTime day;

  /// The form tab that holds the box.
  final int tabIndex;

  /// The web's message: "Loading ETA 03.12.2026 is a past date. A new job cannot have a date before today."
  String get message {
    String two(int n) => n.toString().padLeft(2, '0');
    return '$label ${two(day.day)}.${two(day.month)}.${day.year} is a past date. A new job cannot have a date before today.';
  }
}

/// The past dates of [s] (empty for a saved job); [today] is passed in so tests can fix it.
List<PastDateProblem> pastDateProblems(SalesOrderAddLoaded s, {DateTime? today}) {
  if (s.editId > 0) return const [];
  final now = today ?? DateTime.now();
  final startOfToday = DateTime(now.year, now.month, now.day);
  final boxes = <(String, String, bool, String, int)>[
    if (s.visibleLoadingVessel) ...[
      ('dtpLETAdate', 'Loading ETA', s.checkBoxValueLETA, s.dtpLETAdate, 2),
      ('dtpLETBdate', 'Loading ETB', s.checkBoxValueLETB, s.dtpLETBdate, 2),
      ('dtpLETDdate', 'Loading ETD', s.checkBoxValueLETD, s.dtpLETDdate, 2),
    ],
    if (s.visibleOffVessel) ...[
      ('dtpOETAdate', 'Off ETA', s.checkBoxValueOETA, s.dtpOETAdate, 3),
      ('dtpOETBdate', 'Off ETB', s.checkBoxValueOETB, s.dtpOETBdate, 3),
      ('dtpOETDdate', 'Off ETD', s.checkBoxValueOETD, s.dtpOETDdate, 3),
    ],
    ('dtpPickUpdate', 'Pickup date', s.checkBoxValuePickUp, s.dtpPickUpdate, 4),
    ('dtpDeliverydate', 'Delivery date', s.checkBoxValueDelivery, s.dtpDeliverydate, 4),
  ];
  final out = <PastDateProblem>[];
  for (final (field, label, ticked, value, tab) in boxes) {
    if (!ticked) continue;
    final d = DateTime.tryParse(value);
    if (d == null) continue;
    final day = DateTime(d.year, d.month, d.day);
    if (day.isBefore(startOfToday)) out.add(PastDateProblem(fieldId: field, label: label, day: day, tabIndex: tab));
  }
  return out;
}
