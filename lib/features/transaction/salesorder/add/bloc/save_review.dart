import 'package:maleva/features/transaction/salesorder/add/bloc/past_dates.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_time_must.dart';

// Review before save (owner 2026-12-04 "Check and save", reworked 2026-12-05 in change sale-order-review-before-save):
// before a job is saved the whole form is shown on one page, grouped like the web's single window, with every date
// read back and anything that looks wrong marked. Each marked row names the form box it comes from (the form's
// uniqueId / dateKey) so the page can jump straight to it.
//
// A row that "blocks" stops the save: what the form's save would refuse (customer, job type, no item line, a
// must-fill box) plus the job status and the web's past-date rule on a new job. Every other mark is a warning the
// user may save past. It only reads the form: nothing here changes a value. Pure Dart, so it is unit-testable.

/// How a row reads on the review page.
enum ReviewLevel { ok, warning, missing }

/// Form tabs: 0 Job, 1 Cargo, 2 Loading vessel, 3 Off vessel, 4 Address, 5 Forwarding.
class ReviewTab {
  ReviewTab._();
  static const job = 0;
  static const cargo = 1;
  static const loading = 2;
  static const off = 3;
  static const address = 4;
  static const forwarding = 5;
}

/// The jump target of the item lines (the item list on the Job tab).
const String kItemsFieldId = 'items';

/// The note of a row that is empty but usually filled (shown on the page, not as a tab dot).
const String kNotFilled = 'Not filled';

class ReviewRow {
  const ReviewRow(this.label, this.value,
      {this.level = ReviewLevel.ok, this.note, this.fieldId, this.tabIndex = ReviewTab.job, this.blocks = false, this.was});

  final String label;
  final String value;
  final ReviewLevel level;

  /// Why the row is marked: "Past date: …", "Before the ETA".
  final String? note;

  /// The form box to jump to (`search_customer`, `dtpLETAdate`); null when there is none.
  final String? fieldId;
  final int tabIndex;

  /// True when the save is stopped until this row is fixed.
  final bool blocks;

  /// Editing a saved job: the value as the job was opened, when it differs ("" when it was empty).
  final String? was;

  bool get changed => was != null;
  bool get marked => level != ReviewLevel.ok;

  ReviewRow withWas(String? old) => ReviewRow(label, value,
      level: level, note: note, fieldId: fieldId, tabIndex: tabIndex, blocks: blocks, was: old);
}

class ReviewSection {
  const ReviewSection(this.title, this.tabIndex, this.rows);

  final String title;

  /// The form tab Edit opens for the section.
  final int tabIndex;
  final List<ReviewRow> rows;

  int get problems => rows.where((r) => r.marked).length;
  int get changes => rows.where((r) => r.changed).length;
}

class SaveReview {
  const SaveReview(this.sections);

  final List<ReviewSection> sections;

  Iterable<ReviewRow> get _rows => sections.expand((s) => s.rows);

  /// Rows that stop the save.
  List<ReviewRow> get blocking => _rows.where((r) => r.blocks).toList();

  /// Rows to check (the save may go on).
  int get warnings => _rows.where((r) => r.marked && !r.blocks).length;

  /// Rows changed since the job was opened.
  int get changes => _rows.where((r) => r.changed).length;

  /// The first row to fix, for "Fix first".
  ReviewRow? get firstBlocking {
    for (final r in _rows) {
      if (r.blocks) return r;
    }
    return null;
  }

  /// True when tab [tab] has at least one filled box and nothing marked (the tab bar's green tick).
  bool tabFilled(int tab) {
    final rows = _rows.where((r) => r.tabIndex == tab && r.fieldId != null).toList();
    return rows.isNotEmpty && rows.every((r) => !r.marked) && rows.any((r) => r.value != 'Cleared');
  }

  /// The tab dot: missing (red) for a stop, warning (orange) for a check, ok for none. "Not filled" rows do not
  /// mark a tab (an optional box left empty is no mistake).
  ReviewLevel tabLevel(int tab) {
    var level = ReviewLevel.ok;
    for (final r in _rows.where((r) => r.tabIndex == tab)) {
      if (r.blocks) return ReviewLevel.missing;
      if (r.marked && r.note != kNotFilled) level = ReviewLevel.warning;
    }
    return level;
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// `06 Dec 2026 09:00` (Malaysia time, as typed on the form).
String reviewDateText(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)} ${_months[d.month - 1]} ${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// `2`, `2.5`: a quantity without a trailing `.0`.
String _qty(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// "qty 0, rate 0" / "rate 0" / "qty 0" (the web's `noPriceWhy`).
String noPriceWhy(double qty, double rate) =>
    [if (!(qty > 0)) 'qty 0', if (!(rate > 0)) 'rate 0'].join(', ');

const String kPastNote = 'Past date: a new job cannot have a date before today';

/// The review page for [s]. [now] is today's time (passed in so tests can fix it); [mustFill] the job type's
/// must-fill box names (`mustFillNames`); [original] the saved job as it was opened, for the changed marks.
SaveReview buildSaveReview(SalesOrderAddLoaded s,
    {DateTime? now, Set<String> mustFill = const {}, SalesOrderAddLoaded? original}) {
  final review = _build(s, now: now, mustFill: mustFill);
  if (original == null || s.editId <= 0) return review;
  return _markChanges(review, _build(original, now: now, mustFill: mustFill));
}

SaveReview _build(SalesOrderAddLoaded s, {DateTime? now, required Set<String> mustFill}) {
  final today = now ?? DateTime.now();
  final isNew = s.editId <= 0;
  final past = {for (final p in pastDateProblems(s, today: today)) p.fieldId: p};
  final must = {for (final m in missingMustFillAll(s, mustFill)) m.fieldId: m};

  DateTime? date(bool ticked, String value) => ticked ? DateTime.tryParse(value) : null;

  ReviewRow mustRow(String label, MissingBox m) => ReviewRow(label, kNotFilled,
      level: ReviewLevel.missing, note: m.message, fieldId: m.fieldId, tabIndex: m.tabIndex, blocks: true);

  // One date row: read back; a stop when it is a past date on a new job (or a missing must-fill box); a warning
  // when it is before [after] or far ahead.
  ReviewRow? dateRow(String label, bool visible, bool ticked, String value, String fieldId, int tab,
      {DateTime? after, String? afterLabel, bool expected = false}) {
    if (!visible) return null;
    final d = date(ticked, value);
    if (d == null) {
      if (must[fieldId] != null) return mustRow(label, must[fieldId]!);
      return expected
          ? ReviewRow(label, 'Not set', level: ReviewLevel.warning, note: kNotFilled, fieldId: fieldId, tabIndex: tab)
          : null;
    }
    if (past[fieldId] != null) {
      return ReviewRow(label, reviewDateText(d),
          level: ReviewLevel.missing, note: kPastNote, fieldId: fieldId, tabIndex: tab, blocks: true);
    }
    String? note;
    if (after != null && d.isBefore(after)) {
      note = 'Before the $afterLabel';
    } else if (d.isAfter(today.add(const Duration(days: 365)))) {
      note = 'More than a year ahead: check the year';
    }
    return ReviewRow(label, reviewDateText(d),
        level: note == null ? ReviewLevel.ok : ReviewLevel.warning, note: note, fieldId: fieldId, tabIndex: tab);
  }

  ReviewRow? text(String label, String value, String? fieldId, int tab, {bool visible = true, bool expected = false}) {
    if (!visible) return null;
    final v = value.trim();
    if (v.isEmpty) {
      if (fieldId != null && must[fieldId] != null) return mustRow(label, must[fieldId]!);
      return expected
          ? ReviewRow(label, kNotFilled, level: ReviewLevel.warning, note: kNotFilled, fieldId: fieldId, tabIndex: tab)
          : null;
    }
    return ReviewRow(label, v, fieldId: fieldId, tabIndex: tab);
  }

  ReviewRow required(String label, String value, bool chosen, String fieldId) => chosen && value.trim().isNotEmpty
      ? ReviewRow(label, value.trim(), fieldId: fieldId)
      : ReviewRow(label, 'Not chosen',
          level: ReviewLevel.missing, note: 'Needed to save', fieldId: fieldId, blocks: true);

  List<ReviewRow> rows(List<ReviewRow?> all) => all.whereType<ReviewRow>().toList();

  // ── Customer & job ──
  final saleDate = DateTime.tryParse(s.dtpSaleOrderdate);
  final sections = <ReviewSection>[
    ReviewSection('Customer & job', ReviewTab.job, rows([
      // job-number-from-server: a new job's number is counted by the server on save, not the preview number
      ReviewRow('Job no', isNew ? 'Given by the server when saved' : s.txtJobNo.trim()),
      if (saleDate != null)
        ReviewRow('Job date', reviewDateText(saleDate).substring(0, 11)),
      required('Customer', s.txtCustomer, s.custId > 0, 'search_customer'),
      text('End customer', s.txtEndCustomer, 'search_end_customer', ReviewTab.job),
      text('Bill type', s.dropdownValue, null, ReviewTab.job),
      required('Job type', s.txtJobType, s.jobTypeId > 0, 'search_jobtype'),
      required('Job status', s.txtJobStatus, s.statusId > 0, 'search_jobstatus'),
      text('Remarks', s.txtRemarks, 'txt_remarks', ReviewTab.job),
      text('DO description', s.txtDoDescription, 'txt_dodescription', ReviewTab.job),
    ])),
  ];

  // ── Route & ports ──
  final loadNamed = s.txtLoadingVessel.trim().isNotEmpty;
  final offNamed = s.txtOffVessel.trim().isNotEmpty;
  sections.add(ReviewSection('Route & ports', ReviewTab.address, rows([
    text('Origin', s.txtOrigin, s.visibleGC ? 'search_origin_gc' : 'txt_origin_normal', ReviewTab.address,
        visible: s.visibleOrigin),
    text('Destination', s.txtDestination, s.visibleGC ? 'search_dest_gc' : 'txt_dest_normal', ReviewTab.address,
        visible: s.visibleDestination),
    if (s.visibleLoadingVessel) ...[
      text('Loading vessel', s.txtLoadingVessel, 'txt_loadingvessel', ReviewTab.loading, expected: true),
      text('Loading port', s.txtLPort, 'search_l_port', ReviewTab.loading, visible: s.visibleLPort, expected: loadNamed),
      text('Loading SCN', s.txtLSCN, 'txt_l_scn', ReviewTab.loading, visible: s.visibleLScn),
      text('Loading agent', s.txtLAgentCompany, 'search_l_shippingagent', ReviewTab.loading,
          visible: s.visibleLShippingAgent),
    ],
    if (s.visibleOffVessel) ...[
      text('Off vessel', s.txtOffVessel, 'txt_offvessel', ReviewTab.off, expected: true),
      text('Off port', s.txtOPort, 'search_o_port', ReviewTab.off, visible: s.visibleOPort, expected: offNamed),
      text('Off SCN', s.txtOSCN, 'txt_o_scn', ReviewTab.off, visible: s.visibleOScn),
      text('Off agent', s.txtOAgentCompany, 'search_o_shippingagent', ReviewTab.off, visible: s.visibleOShippingAgent),
    ],
  ])));

  // ── Dates (every date of the job in one list) ──
  final lEta = date(s.checkBoxValueLETA, s.dtpLETAdate);
  final oEta = date(s.checkBoxValueOETA, s.dtpOETAdate);
  final pickup = date(s.checkBoxValuePickUp, s.dtpPickUpdate);
  final whEntry = date(s.checkBoxValueWHEntry, s.dtpWHEntrydate);
  sections.add(ReviewSection('Dates', ReviewTab.loading, rows([
    if (s.visibleLoadingVessel) ...[
      dateRow('Loading ETA', s.visibleLETA, s.checkBoxValueLETA, s.dtpLETAdate, 'dtpLETAdate', ReviewTab.loading,
          expected: loadNamed),
      dateRow('Loading ETB', s.visibleLETB, s.checkBoxValueLETB, s.dtpLETBdate, 'dtpLETBdate', ReviewTab.loading,
          after: lEta, afterLabel: 'ETA'),
      dateRow('Loading ETD', s.visibleLETD, s.checkBoxValueLETD, s.dtpLETDdate, 'dtpLETDdate', ReviewTab.loading,
          after: lEta, afterLabel: 'ETA'),
      dateRow('Flight time', s.visibleFlightTime, s.checkBoxValueFlightTime, s.dtpFlightTimedate, 'dtpFlightTimedate',
          ReviewTab.loading),
    ],
    if (s.visibleOffVessel) ...[
      dateRow('Off ETA', s.visibleOETA, s.checkBoxValueOETA, s.dtpOETAdate, 'dtpOETAdate', ReviewTab.off,
          expected: offNamed),
      dateRow('Off ETB', s.visibleOETB, s.checkBoxValueOETB, s.dtpOETBdate, 'dtpOETBdate', ReviewTab.off,
          after: oEta, afterLabel: 'ETA'),
      dateRow('Off ETD', s.visibleOETD, s.checkBoxValueOETD, s.dtpOETDdate, 'dtpOETDdate', ReviewTab.off,
          after: oEta, afterLabel: 'ETA'),
    ],
    dateRow('Pickup', true, s.checkBoxValuePickUp, s.dtpPickUpdate, 'dtpPickUpdate', ReviewTab.address),
    dateRow('Delivery', true, s.checkBoxValueDelivery, s.dtpDeliverydate, 'dtpDeliverydate', ReviewTab.address,
        after: pickup, afterLabel: 'pickup'),
    dateRow('Warehouse in', true, s.checkBoxValueWHEntry, s.dtpWHEntrydate, 'dtpWHEntrydate', ReviewTab.address),
    dateRow('Warehouse out', true, s.checkBoxValueWHExit, s.dtpWHExitdate, 'dtpWHExitdate', ReviewTab.address,
        after: whEntry, afterLabel: 'warehouse in'),
  ])));

  // ── Cargo ──
  sections.add(ReviewSection('Cargo', ReviewTab.cargo, rows([
    text('Commodity', s.txtCommodityType, 'search_commodity', ReviewTab.cargo),
    text('Weight', s.txtWeight, 'txt_weight', ReviewTab.cargo),
    text('Quantity', s.txtQuantity, 'txt_quantity', ReviewTab.cargo),
    text('Truck size', s.dropdownValueTruckSize ?? s.txtTruckSize, 'txt_trucksize', ReviewTab.cargo),
    text('AWB no', s.txtAWBNo, 'txt_awbno', ReviewTab.cargo, visible: s.visibleAWBNo),
    text('BL no', s.txtBLCopy, 'txt_blcopy', ReviewTab.cargo, visible: s.visibleBLCopy),
    text('Cargo status', s.txtCargo, 'search_cargo', ReviewTab.cargo),
    text('PTW no', s.txtPTWNo, 'txt_ptwno', ReviewTab.cargo),
  ])));

  // ── Items & charges (the save needs one line; a line with rate or qty 0 is the web's "no price yet") ──
  final items = <ReviewRow>[];
  if (s.productViewList.isEmpty) {
    items.add(const ReviewRow('Items', 'No item line',
        level: ReviewLevel.missing, note: 'Add at least one item', fieldId: kItemsFieldId, blocks: true));
  } else {
    for (final p in s.productViewList) {
      final why = noPriceWhy(p.ItemQty, p.SalesRate);
      items.add(ReviewRow(
        p.ProductName.trim().isEmpty ? (p.ProductCode.trim().isEmpty ? 'Item' : p.ProductCode.trim()) : p.ProductName.trim(),
        '${_qty(p.ItemQty)} × ${p.SalesRate.toStringAsFixed(2)} = ${p.Amount.toStringAsFixed(2)}',
        level: why.isEmpty ? ReviewLevel.ok : ReviewLevel.warning,
        note: why.isEmpty ? null : 'No price yet ($why)',
        fieldId: kItemsFieldId,
      ));
    }
    items.add(ReviewRow('Total', s.totalAmount.toStringAsFixed(2), fieldId: kItemsFieldId));
  }
  sections.add(ReviewSection('Items & charges', ReviewTab.job, items));

  // ── Forwarding ──
  if (s.visibleFORWARDING || s.visibleZB) {
    const f = ReviewTab.forwarding;
    sections.add(ReviewSection('Forwarding', f, rows([
      text('Forwarding 1', s.dropdownValueFW1 ?? '', null, f, visible: s.visibleFW1),
      dateRow('Forwarding 1 date', s.visibleFW1, s.checkBoxValueFW1, s.dtpFW1date, 'dtpFW1date', f),
      text('SMK no 1', s.txtSmk1, 'txt_smk_1', f, visible: s.visibleFW1),
      text('Forwarding 2', s.dropdownValueFW2 ?? '', null, f, visible: s.visibleFW2),
      dateRow('Forwarding 2 date', s.visibleFW2, s.checkBoxValueFW2, s.dtpFW2date, 'dtpFW2date', f),
      text('SMK no 2', s.txtSmk2, 'txt_smk_2', f, visible: s.visibleFW2),
      text('Forwarding 3', s.dropdownValueFW3 ?? '', null, f, visible: s.visibleFW3),
      dateRow('Forwarding 3 date', s.visibleFW3, s.checkBoxValueFW3, s.dtpFW3date, 'dtpFW3date', f),
      text('SMK no 3', s.txtSmk3, 'txt_smk_3', f, visible: s.visibleFW3),
      text('ZB ref 1', s.txtZBRef1, null, f, visible: s.visibleZB),
      text('ZB ref 2', s.txtZBRef2, null, f, visible: s.visibleZB),
    ])));
  }

  // ── Addresses ──
  String addresses(List<dynamic> list, String typed) {
    final all = [...list.map((a) => a.toString().trim()), if (typed.trim().isNotEmpty) typed.trim()]
        .where((a) => a.isNotEmpty)
        .toList();
    if (all.isEmpty) return '';
    // the first line of each address (the company), as the form shows it in bold
    final firsts = all.map((a) => a.split('\n').first.trim()).toList();
    return all.length == 1 ? firsts.first : '${all.length} addresses: ${firsts.join(' · ')}';
  }

  const a = ReviewTab.address;
  sections.add(ReviewSection('Addresses', a, rows([
    text('Pickup address', addresses(s.pickUpAddressList, s.txtPickUpAddress), 'addr_pickup', a),
    text('Delivery address', addresses(s.deliveryAddressList, s.txtDeliveryAddress), 'addr_delivery', a),
    text('Warehouse address', s.txtWarehouseAddress, 'addr_warehouse', a),
  ])));

  return SaveReview(sections.where((sec) => sec.rows.isNotEmpty).toList());
}

/// Marks each row whose value differs from [before] (the job as it was opened); a row that was filled and is now
/// empty is added back as "Cleared".
SaveReview _markChanges(SaveReview now, SaveReview before) {
  String key(ReviewSection s, ReviewRow r) => '${s.title}|${r.label}';
  final old = <String, String>{
    for (final s in before.sections)
      for (final r in s.rows) key(s, r): r.value,
  };
  final seen = <String>{};
  final sections = <ReviewSection>[];
  for (final s in now.sections) {
    final rows = <ReviewRow>[];
    for (final r in s.rows) {
      final k = key(s, r);
      seen.add(k);
      final was = old[k];
      final emptyNow = r.value == kNotFilled || r.value == 'Not set' || r.value == 'Not chosen';
      final emptyBefore = was == null || was == kNotFilled || was == 'Not set' || was == 'Not chosen';
      if (emptyNow && emptyBefore) {
        rows.add(r);
      } else if (was == null) {
        rows.add(r.withWas(''));
      } else {
        rows.add(was == r.value ? r : r.withWas(emptyBefore ? '' : was));
      }
    }
    sections.add(ReviewSection(s.title, s.tabIndex, rows));
  }
  // rows that were filled when the job was opened and are now left off (emptied)
  for (final s in before.sections) {
    for (final r in s.rows) {
      final k = key(s, r);
      if (seen.contains(k) || r.value == kNotFilled || r.value == 'Not set') continue;
      final i = sections.indexWhere((x) => x.title == s.title);
      final cleared = ReviewRow(r.label, 'Cleared', fieldId: r.fieldId, tabIndex: r.tabIndex, was: r.value);
      if (i < 0) {
        sections.add(ReviewSection(s.title, s.tabIndex, [cleared]));
      } else {
        sections[i] = ReviewSection(s.title, s.tabIndex, [...sections[i].rows, cleared]);
      }
    }
  }
  return SaveReview(sections);
}
