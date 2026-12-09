import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'cs_board_models.dart';

/// The pure rules of the CS job board, ported from the web (`maleva-front-end/src/features/cs-job-board/model`:
/// lanes.ts, sections.ts, rowFilters.ts, viewConfig.ts, jobActions.ts). `today` is the phone's date as yyyy-MM-dd.

/// Who may open the board: the CS roles (100 Super Admin, 200 Admin, 300 Customer Service), as the web route.
const Set<int> csBoardRoleIds = {100, 200, 300};

/// The phone's date as yyyy-MM-dd.
String csToday([DateTime? now]) => DateFormat('yyyy-MM-dd').format(now ?? DateTime.now());

String csIsoDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

// ─── lanes and section colours ───────────────────────────────────────────────

class CsTone {
  const CsTone(this.background, this.foreground);
  final Color background;
  final Color foreground;
}

class CsLaneMeta {
  const CsLaneMeta(this.label, this.tone);
  final String label;
  final CsTone tone;
}

const Map<String, CsLaneMeta> csLaneMeta = {
  'ENQUIRY': CsLaneMeta('New enquiries', CsTone(Color(0xFFFFEDD5), Color(0xFF9A3412))),
  'TODAY': CsLaneMeta("Today's collection", CsTone(Color(0xFFFEF3C7), Color(0xFF92400E))),
  'OVERDUE': CsLaneMeta('Past date, not updated', CsTone(Color(0xFFFEE2E2), Color(0xFF991B1B))),
  'TOMORROW': CsLaneMeta('Tomorrow collection', CsTone(Color(0xFFFEFCE8), Color(0xFF854D0E))),
  'PLANNED': CsLaneMeta('Future jobs', CsTone(Color(0xFFF1F5F9), Color(0xFF334155))),
  'COLLECTED': CsLaneMeta('Cargo collected', CsTone(Color(0xFFE0F2FE), Color(0xFF075985))),
  'AT_WAREHOUSE': CsLaneMeta('At warehouse', CsTone(Color(0xFFE0E7FF), Color(0xFF3730A3))),
  'ONBOARD_DONE': CsLaneMeta('On board done', CsTone(Color(0xFFCCFBF1), Color(0xFF115E59))),
  'WAITING_POD': CsLaneMeta('Waiting for POD', CsTone(Color(0xFFF3E8FF), Color(0xFF6B21A8))),
  'WAITING_BILLING': CsLaneMeta('Waiting for billing', CsTone(Color(0xFFFFE4E6), Color(0xFF9F1239))),
  'COMPLETED': CsLaneMeta('Closed', CsTone(Color(0xFFD1FAE5), Color(0xFF065F46))),
  'TODAY_DELIVERY': CsLaneMeta('Today delivery', CsTone(Color(0xFFECFCCB), Color(0xFF3F6212))),
  'TODAY_VESSEL': CsLaneMeta("Today's vessel", CsTone(Color(0xFFCFFAFE), Color(0xFF155E75))),
};

CsLaneMeta laneMetaOf(String lane) => csLaneMeta[lane] ?? CsLaneMeta(lane, csBlankTone);

const csGroupTone = CsTone(Color(0xFFEDE9FE), Color(0xFF5B21B6));
const csValueTone = CsTone(Color(0xFFEFF6FF), Color(0xFF1E3A8A));

// A colour per job status (owner 2026-11-27), the same rules and colours as the web board (statusColour.ts):
// assigned = blue, waiting on the customer = red, L-vessel = amber, O-vessel = orange, flight = sky, airport = cyan,
// warehouse = teal, delivered / onboard = green, POD = lime, billing = violet, complete = solid green, cancel = grey.
const _sBlue = CsTone(Color(0xFFDBEAFE), Color(0xFF1E40AF));
const _sSky = CsTone(Color(0xFFE0F2FE), Color(0xFF075985));
const _sRed = CsTone(Color(0xFFFEE2E2), Color(0xFF991B1B));
const _sAmber = CsTone(Color(0xFFFEF3C7), Color(0xFF78350F));
const _sOrange = CsTone(Color(0xFFFFEDD5), Color(0xFF7C2D12));
const _sYellow = CsTone(Color(0xFFFEF9C3), Color(0xFF713F12));
const _sCyan = CsTone(Color(0xFFCFFAFE), Color(0xFF155E75));
const _sTeal = CsTone(Color(0xFFCCFBF1), Color(0xFF115E59));
const _sGreen = CsTone(Color(0xFFDCFCE7), Color(0xFF166534));
const _sLime = CsTone(Color(0xFFECFCCB), Color(0xFF365314));
const _sViolet = CsTone(Color(0xFFEDE9FE), Color(0xFF5B21B6));
const _sComplete = CsTone(Color(0xFF059669), Color(0xFFFFFFFF));
const _sGrey = CsTone(Color(0xFFF1F5F9), Color(0xFF64748B));
const _sPink = CsTone(Color(0xFFFCE7F3), Color(0xFF9D174D));
const _sFuchsia = CsTone(Color(0xFFFAE8FF), Color(0xFF86198F));
const _sIndigo = CsTone(Color(0xFFE0E7FF), Color(0xFF3730A3));
const _sRose = CsTone(Color(0xFFFFE4E6), Color(0xFF9F1239));
const _sStone = CsTone(Color(0xFFF5F5F4), Color(0xFF44403C));

final _statusRules = <(RegExp, CsTone)>[
  (RegExp('CANCEL'), _sGrey),
  (RegExp('JOB ?COMPLET'), _sComplete),
  (RegExp('BILLING|INVOICE'), _sViolet),
  (RegExp('POD'), _sLime),
  (RegExp('CUS(TOMER)? ?INSTRUCTION|WAITING (FOR )?CUS|HOLD'), _sRed),
  (RegExp('L ?VESSEL|LOADING VESSEL'), _sAmber),
  (RegExp('O ?VESSEL|OFF ?VESSEL'), _sOrange),
  (RegExp('FLIGHT'), _sSky),
  (RegExp('AIRPORT|KLIA'), _sCyan),
  (RegExp('WAREHOUSE'), _sTeal),
  (RegExp('DELIVERY DONE|DELIVERED|ON ?BOARD|ONBOARD|LOADED'), _sGreen),
  (RegExp('COLLECTED|PICK ?UP|TRUCK'), _sIndigo),
  (RegExp('PERMIT|CUSTOMS|K8|K1|K2|K3|ZB'), _sPink),
  (RegExp('ASSIGNED|NEW|PENDING|OPEN'), _sBlue),
];

const _statusSpare = [_sFuchsia, _sYellow, _sRose, _sStone, _sPink, _sTeal, _sOrange, _sIndigo];

/// The colour of a job status name; no status = grey. A status no rule knows keeps one steady colour from its name
/// (the same one the web board picks).
CsTone csStatusToneOf(String? name) {
  final text = (name ?? '').toUpperCase().replaceAll(RegExp(r'[-_]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return _sGrey;
  for (final (pattern, tone) in _statusRules) {
    if (pattern.hasMatch(text)) return tone;
  }
  var hash = 0;
  for (final unit in text.runes) {
    hash = (hash * 31 + unit) & 0xFFFFFFFF;
  }
  return _statusSpare[hash % _statusSpare.length];
}
const csBlankTone = CsTone(Color(0xFFF1F5F9), Color(0xFF475569));

/// The vessel day filters, in the Excel's order.
const List<(String, String)> csVesselDays = [
  ('TODAY', "Today's vessel"),
  ('TOMORROW', 'Tomorrow vessel'),
  ('LATER', 'Upcoming vessel'),
  ('PAST', 'Vessel gone'),
];

/// The row colours the Excel used (hex), with names the team can read.
const List<(String, String)> csPalette = [
  ('EA9999', 'Light red'),
  ('B6D7A8', 'Light green'),
  ('FFFF00', 'Yellow'),
  ('60CBF3', 'Blue'),
  ('93C47D', 'Green'),
  ('FF9900', 'Orange'),
  ('9FC5E8', 'Sky blue'),
  ('F4CCCC', 'Pink'),
  ('FFE599', 'Sand'),
  ('EAD1DC', 'Lilac'),
  ('C1E4F5', 'Ice blue'),
  ('F3F3F3', 'Grey'),
];

/// "EA9999" as a colour; null for nothing or a broken value.
Color? csHexColor(String? hex) {
  final value = hex?.replaceAll('#', '').trim() ?? '';
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return Color(int.parse('FF$value', radix: 16));
}

// ─── sections and grouping (sections.ts) ─────────────────────────────────────

enum CsGroupBy { section, vesselDate, collectionDate, vessel, customer, jobType, port, group, none }

const Map<CsGroupBy, String> csGroupByLabels = {
  CsGroupBy.section: 'Section',
  CsGroupBy.vesselDate: 'Vessel date',
  CsGroupBy.collectionDate: 'Collection date',
  CsGroupBy.vessel: 'Vessel',
  CsGroupBy.customer: 'Customer',
  CsGroupBy.jobType: 'Job type',
  CsGroupBy.port: 'Port',
  CsGroupBy.group: 'My group',
  CsGroupBy.none: 'None',
};

CsGroupBy? groupByOf(dynamic value) {
  for (final g in CsGroupBy.values) {
    if (g.name == value) return g;
  }
  return null;
}

/// The computed sections, top to bottom, as the team reads the day.
const List<String> csSectionOrder = [
  'OVERDUE',
  'TODAY',
  'TODAY_DELIVERY',
  'TODAY_VESSEL',
  'TOMORROW',
  'COLLECTED',
  'AT_WAREHOUSE',
  'ONBOARD_DONE',
  'WAITING_POD',
  'WAITING_BILLING',
  'PLANNED',
  'ENQUIRY',
  'COMPLETED',
];

const _deliveryLanes = {'PLANNED', 'TOMORROW', 'TODAY', 'COLLECTED', 'AT_WAREHOUSE'};
/// Closed jobs have their own sheet, as each person's closed sheet in the CS Excel (owner 2026-11-20).
const csClosedLane = 'COMPLETED';

/// The closed sheet opens a month back; these are the other windows.
const csClosedWindows = <int, String>{7: 'This week', 30: '30 days', 90: '90 days', 365: 'One year'};
const csClosedDefaultDays = 30;

/// The open sheet's rows: never a closed job.
List<CsRow> csOpenRows(List<CsRow> rows) => [for (final r in rows) if (r.lane != csClosedLane) r];

const _vesselDoneLanes = {'ONBOARD_DONE', 'WAITING_POD', 'WAITING_BILLING', 'COMPLETED'};

class CsSection {
  const CsSection({required this.key, required this.label, required this.tone, required this.rows});

  /// Stable across refreshes: what the fold state is kept by.
  final String key;
  final String label;
  final CsTone tone;
  final List<CsRow> rows;
}

String? dayOf(DateTime? value) => value == null ? null : csIsoDay(value);

String? _groupNameOf(CsRow row) {
  final g = row.group?.trim() ?? '';
  return g.isEmpty ? null : g;
}

/// The section the server's lane and today's dates put a row in, ignoring the person's own group.
String derivedSectionOf(CsRow row, String today) {
  if (row.lane == 'OVERDUE' || row.lane == 'TODAY') return row.lane;
  if (dayOf(row.deliveryDate) == today && _deliveryLanes.contains(row.lane)) return 'TODAY_DELIVERY';
  if (row.vesselDay == 'TODAY' && !_vesselDoneLanes.contains(row.lane)) return 'TODAY_VESSEL';
  return row.lane;
}

/// The row's section key: its own group when set (`group:NAME`), else the computed section.
String sectionKeyOf(CsRow row, String today) {
  final group = _groupNameOf(row);
  return group != null ? 'group:${group.toUpperCase()}' : derivedSectionOf(row, today);
}

class _Bucket {
  _Bucket(this.key, this.label, this.tone, this.sort, {this.blank = false});
  final String key;
  final String label;
  final CsTone tone;
  final String sort;
  final bool blank;
  final List<CsRow> rows = [];
}

List<CsSection> _collect(List<CsRow> rows, _Bucket Function(CsRow) bucketOf) {
  final byKey = <String, _Bucket>{};
  for (final row in rows) {
    final b = bucketOf(row);
    byKey.putIfAbsent(b.key, () => b).rows.add(row);
  }
  final buckets = byKey.values.toList()
    ..sort((a, b) {
      final blank = (a.blank ? 1 : 0) - (b.blank ? 1 : 0);
      return blank != 0 ? blank : a.sort.compareTo(b.sort);
    });
  return [for (final b in buckets) CsSection(key: b.key, label: b.label, tone: b.tone, rows: b.rows)];
}

List<CsSection> _bySection(List<CsRow> rows, String today) => _collect(rows, (row) {
      final group = _groupNameOf(row);
      if (group != null) return _Bucket('group:${group.toUpperCase()}', group, csGroupTone, '0 ${group.toUpperCase()}');
      final kind = derivedSectionOf(row, today);
      final meta = laneMetaOf(kind);
      final index = csSectionOrder.indexOf(kind);
      final rank = (index < 0 ? 99 : index).toString().padLeft(2, '0');
      return _Bucket(kind, meta.label, meta.tone, '1 $rank');
    });

String _dayLabel(String day, String today) {
  final label = DateFormat('dd/MM/yyyy (EEEE)').format(DateTime.parse(day));
  return day == today ? '$label · today' : label;
}

/// The order of the day sections, like the CS Excel and the web board (owner 2026-11-20): today first, then the days
/// ahead (21, 22, ...), then the past days, the latest first; "no date" stays last.
String daySortKey(String day, String today) {
  if (day == today) return '0';
  if (day.compareTo(today) > 0) return '1 $day';
  return '2 ${(99999999 - int.parse(day.replaceAll('-', ''))).toString().padLeft(8, '0')}';
}

List<CsSection> _byDay(List<CsRow> rows, String today, String prefix, DateTime? Function(CsRow) dateOf, String none) {
  final sorted = [...rows]..sort((a, b) => (dayOf(dateOf(a)) ?? '').compareTo(dayOf(dateOf(b)) ?? ''));
  return _collect(sorted, (row) {
    final day = dayOf(dateOf(row));
    if (day == null) return _Bucket('$prefix:none', none, csBlankTone, '', blank: true);
    return _Bucket('$prefix:$day', _dayLabel(day, today), day == today ? laneMetaOf('TODAY').tone : csValueTone, daySortKey(day, today));
  });
}

List<CsSection> _byText(List<CsRow> rows, String prefix, String? Function(CsRow) textOf, String none,
        [CsTone tone = csValueTone]) =>
    _collect(rows, (row) {
      final value = textOf(row)?.trim() ?? '';
      if (value.isEmpty) return _Bucket('$prefix:none', none, csBlankTone, '', blank: true);
      return _Bucket('$prefix:${value.toUpperCase()}', value, tone, value.toUpperCase());
    });

/// The phone's date as yyyy-MM-dd.
String _todayText() => dayOf(DateTime.now())!;

/// True when the board shows the job's off vessel in place of its loading vessel (as the web board's vesselSide.ts).
/// An off-land job (no loading ETA / ETB) always does. A vessel-to-vessel job (owner 2026-12-09, MY002607360: EVER
/// BLOOM off 10/12, EVER LAMBENT loading 29/12) shows the off vessel, its day and OFF until the off-land day has
/// passed, then the loading vessel.
bool csShowsOffVessel(CsRow row, [String? today]) {
  final offDay = dayOf(row.offEtb ?? row.offEta);
  final hasOff = (row.offVessel?.trim().isNotEmpty ?? false) || offDay != null;
  if (!hasOff) return false;
  final loadDay = dayOf(row.etb ?? row.eta);
  if (loadDay == null) return true;
  if (offDay == null || offDay.compareTo(today ?? _todayText()) < 0) return false;
  return offDay.compareTo(loadDay) <= 0;
}

/// ETB, else ETA, of the vessel the board shows (owner 2026-11-25 off-land, 2026-12-09 vessel to vessel).
DateTime? vesselDateOf(CsRow row) => csShowsOffVessel(row)
    ? row.offEtb ?? row.offEta ?? row.etb ?? row.eta
    : row.etb ?? row.eta ?? row.offEtb ?? row.offEta;

/// True when the row's vessel times come from the off vessel.
bool csOffVesselTimes(CsRow row) => (row.offEtb != null || row.offEta != null) && csShowsOffVessel(row);

/// The vessel name the board shows: the off vessel while [csShowsOffVessel], else the loading vessel.
String? csShownVessel(CsRow row) =>
    csShowsOffVessel(row) && row.offVessel != null ? row.offVessel : row.vessel ?? row.offVessel;

/// The card's vessel line in the team Excel's order (owner 2026-11-28, as the web board's columns): ETA · ETB ·
/// vessel · ETD. An off-land job shows its off vessel and the off vessel's times, marked OFF.
String csVesselLine(CsRow row) {
  final offTimes = csOffVesselTimes(row);
  final offName = row.offVessel != null && csShowsOffVessel(row);
  final eta = offTimes ? row.offEta : row.eta;
  final etb = offTimes ? row.offEtb : row.etb;
  final etd = offTimes ? row.offEtd : row.etd;
  final vessel = offName ? row.offVessel : row.vessel;
  return [
    if (eta != null) 'ETA ${csShortDateTime(eta)}',
    if (etb != null) 'ETB ${csShortDateTime(etb)}',
    if (vessel != null) offName ? '$vessel (OFF)' : vessel,
    if (etd != null) 'ETD ${csShortDateTime(etd)}',
  ].join('  ·  ');
}

/// The card's next line, as the Excel: Collection · AWB · Truck (the plan's first, else the job's own).
String csCollectLine(CsRow row) => [
      if (row.pickupDate != null) 'Collect ${csShortDateTime(row.pickupDate)}',
      if (row.awbNo != null && row.awbNo!.trim().isNotEmpty) 'AWB ${row.awbNo!.trim()}',
      if (row.planTruck != null)
        'Truck ${row.planTruck} (plan)'
      else if (row.truck != null)
        'Truck ${row.truck}',
    ].join('  ·  ');

/// Port (the L Port, else the O Port) · Cargo.
String csPortCargoLine(CsRow row) => [
      if ((row.port ?? row.offPort) != null) (row.port ?? row.offPort)!,
      if (row.quantity != null) row.quantity!,
    ].join('  ·  ');

/// The rows cut into sections for the chosen Group by; `none` is one section with no header.
List<CsSection> groupRows(List<CsRow> rows, CsGroupBy groupBy, String today) {
  switch (groupBy) {
    case CsGroupBy.section:
      return _bySection(rows, today);
    case CsGroupBy.vesselDate:
      return _byDay(rows, today, 'vesselDate', vesselDateOf, 'No vessel date');
    case CsGroupBy.collectionDate:
      return _byDay(rows, today, 'collectionDate', (r) => r.pickupDate, 'No collection date');
    case CsGroupBy.vessel:
      return _byText(rows, 'vessel', (r) => csShownVessel(r)?.toUpperCase(), '(no vessel yet)');
    case CsGroupBy.customer:
      return _byText(rows, 'customer', (r) => r.customer, 'No customer');
    case CsGroupBy.jobType:
      return _byText(rows, 'jobType', (r) => r.jobType, 'No job type');
    case CsGroupBy.port:
      return _byText(rows, 'port', (r) => r.port?.toUpperCase(), 'No port');
    case CsGroupBy.group:
      return _byText(rows, 'group', _groupNameOf, 'No group', csGroupTone);
    case CsGroupBy.none:
      return rows.isEmpty ? const [] : [CsSection(key: 'all', label: 'All rows', tone: csBlankTone, rows: rows)];
  }
}

// ─── screen filters and follow-ups (rowFilters.ts) ───────────────────────────

/// A follow-up is due on its date and stays due (overdue) until the date is moved or cleared.
bool isFollowUpDue(String? followUpDate, String today) =>
    followUpDate != null && followUpDate.length >= 10 && followUpDate.substring(0, 10).compareTo(today) <= 0;

bool isFollowUpOverdue(String? followUpDate, String today) =>
    followUpDate != null && followUpDate.length >= 10 && followUpDate.substring(0, 10).compareTo(today) < 0;

int countFollowUpsDue(List<CsRow> rows, String today) => rows.where((r) => isFollowUpDue(r.followUpDate, today)).length;

String _portKey(String? port) => (port ?? '').trim().toUpperCase();

/// The distinct ports on the rows, for the port filter.
List<String> portsOf(List<CsRow> rows) =>
    (rows.map((r) => _portKey(r.port)).where((p) => p.isNotEmpty).toSet().toList())..sort();

/// The customers / job types on the rows, by name, for the filter sheet.
List<CsOption> customersOf(List<CsRow> rows) => _optionsOf(rows, (r) => r.customerId, (r) => r.customer);
List<CsOption> jobTypesOf(List<CsRow> rows) => _optionsOf(rows, (r) => r.jobTypeId, (r) => r.jobType);

List<CsOption> _optionsOf(List<CsRow> rows, int? Function(CsRow) idOf, String? Function(CsRow) nameOf) {
  final byId = <int, String>{};
  for (final r in rows) {
    final id = idOf(r);
    if (id != null) byId[id] = nameOf(r) ?? '#$id';
  }
  return [for (final e in byId.entries) CsOption(e.key, e.value)]..sort((a, b) => a.name.compareTo(b.name));
}

class CsRowFilter {
  const CsRowFilter(
      {this.customerIds = const [],
      this.jobTypeIds = const [],
      this.ports = const [],
      this.dueOnly = false,
      this.clearanceToday = false});
  final List<int> customerIds;
  final List<int> jobTypeIds;
  final List<String> ports;

  /// Only rows whose follow-up date is today or past.
  final bool dueOnly;

  /// Only jobs whose clearance date is today (owner 2026-11-27).
  final bool clearanceToday;

  bool get active =>
      customerIds.isNotEmpty || jobTypeIds.isNotEmpty || ports.isNotEmpty || dueOnly || clearanceToday;

  /// The same filter with Today's clearance on or off.
  CsRowFilter withClearanceToday(bool on) => CsRowFilter(
      customerIds: customerIds, jobTypeIds: jobTypeIds, ports: ports, dueOnly: dueOnly, clearanceToday: on);
}

/// The job's clearance is today (the sale order's Clearance Date).
bool isClearanceToday(CsRow row, String today) => (row.clearanceDate ?? '').startsWith(today) && today.isNotEmpty;

/// How many jobs have their clearance today.
int countClearanceToday(List<CsRow> rows, String today) => rows.where((r) => isClearanceToday(r, today)).length;

List<CsRow> filterRows(List<CsRow> rows, CsRowFilter filter, String today) {
  final ports = filter.ports.map(_portKey).toSet();
  return rows
      .where((r) =>
          (filter.customerIds.isEmpty || (r.customerId != null && filter.customerIds.contains(r.customerId))) &&
          (filter.jobTypeIds.isEmpty || (r.jobTypeId != null && filter.jobTypeIds.contains(r.jobTypeId))) &&
          (ports.isEmpty || ports.contains(_portKey(r.port))) &&
          (!filter.dueOnly || isFollowUpDue(r.followUpDate, today)) &&
          (!filter.clearanceToday || isClearanceToday(r, today)))
      .toList();
}

// ─── saved view config (viewConfig.ts) ───────────────────────────────────────

/// What a saved view keeps (design/cs-board-v2.md §3, `ViewDto.config`). Read leniently; written in the web's shape
/// so a view saved on the phone opens the same on the web.
class CsViewConfig {
  const CsViewConfig({
    this.scope = 'me',
    this.employeeId,
    this.lane,
    this.vessel,
    this.search = '',
    this.customerIds = const [],
    this.jobTypeIds = const [],
    this.ports = const [],
    this.groupBy = CsGroupBy.section,
    this.columns,
    this.density = 'compact',
  });

  final String scope;
  final int? employeeId;
  final String? lane;
  final String? vessel;
  final String search;
  final List<int> customerIds;
  final List<int> jobTypeIds;
  final List<String> ports;
  final CsGroupBy groupBy;

  /// The web's column ids after the fixed ones (`x:<field id>` for extra fields); null: the default set.
  final List<String>? columns;
  final String density;

  static List<int> _numbers(dynamic v) =>
      v is List ? v.whereType<num>().where((n) => n == n.toInt() && n > 0).map((n) => n.toInt()).toList() : const [];

  static List<String> _texts(dynamic v) =>
      v is List ? v.whereType<String>().map((t) => t.trim()).where((t) => t.isNotEmpty).toList() : const [];

  static const _fixed = {'actions', 'jobNo'};

  /// A view's config JSON; broken JSON reads as the plain board.
  factory CsViewConfig.parse(String? json) {
    dynamic raw;
    try {
      raw = json == null || json.trim().isEmpty ? const {} : jsonDecode(json);
    } catch (_) {
      raw = const {};
    }
    final m = raw is Map ? raw : const {};
    final scope = m['scope'];
    final employee = m['employeeId'];
    final employeeId = employee is num && employee == employee.toInt() && employee > 0 ? employee.toInt() : null;
    final lane = m['lane'] is String && csLanes.contains(m['lane']) ? m['lane'] as String : null;
    final vessel = m['vessel'] is String && csVesselDays.any((d) => d.$1 == m['vessel']) ? m['vessel'] as String : null;
    return CsViewConfig(
      scope: scope == 'team' || scope == 'all' ? scope as String : 'me',
      employeeId: employeeId,
      lane: lane,
      vessel: vessel,
      search: m['search'] is String ? m['search'] as String : '',
      customerIds: _numbers(m['customerIds']),
      jobTypeIds: _numbers(m['jobTypeIds']),
      ports: _texts(m['ports']),
      groupBy: groupByOf(m['groupBy']) ?? CsGroupBy.vesselDate,
      columns: m['columns'] is List ? _texts(m['columns']).where((c) => !_fixed.contains(c)).toList() : null,
      density: m['density'] == 'normal' ? 'normal' : 'compact',
    );
  }

  /// The config JSON in the shape of design §3 (keys always present).
  String serialize() => jsonEncode({
        'scope': scope,
        'employeeId': employeeId,
        'lane': lane,
        'vessel': vessel,
        'search': search.trim(),
        'customerIds': customerIds,
        'jobTypeIds': jobTypeIds,
        'ports': ports,
        'groupBy': groupBy.name,
        'columns': columns == null ? null : ['jobNo', ...columns!],
        'density': density,
      });

  /// The extra fields to show on a card: the view's `x:<id>` columns in order, or every field when the view keeps
  /// the default set.
  List<CsField> extraFields(List<CsField> fields) {
    final chosen = columns;
    if (chosen == null) return fields;
    final byId = {for (final f in fields) 'x:${f.id}': f};
    return [
      for (final c in chosen)
        if (byId[c] != null) byId[c]!
    ];
  }

  /// Whether the view shows the v2 Next step column (default set: yes).
  bool showsColumn(String id) => columns == null || columns!.contains(id);
}

// ─── actions (jobActions.ts) ─────────────────────────────────────────────────

class CsAction {
  const CsAction(this.type, this.label, this.show);
  final String type;
  final String label;
  final bool Function(CsRow) show;
}

/// The quick actions on a job, in the order a job moves. CS stops at waiting for billing (owner, 2026-11-18): there
/// is no "Billed" here.
final List<CsAction> csJobActions = [
  CsAction('COLLECTED', 'Cargo collected', (r) => !r.collected && r.lane != 'COMPLETED'),
  CsAction('AT_WAREHOUSE', 'At warehouse', (r) => r.lane != 'AT_WAREHOUSE' && r.lane != 'COMPLETED'),
  CsAction('ONBOARD_DONE', 'On board done', (r) => r.lane != 'COMPLETED'),
  CsAction('FILES_SENT', 'Job files sent', (r) => !r.filesSent),
  CsAction('POD_SENT', 'POD sent (to billing)', (r) => !r.podSent),
];

/// The step ticks on a card: Collected / Files / POD.
List<(String, String, bool)> stepsOf(CsRow r) => [
      ('COLLECTED', 'Collected', r.collected),
      ('FILES_SENT', 'Files', r.filesSent),
      ('POD_SENT', 'POD', r.podSent),
    ];

// ─── the editable board fields (the server's BoardField names) ───────────────

enum CsFieldKind { text, dateTime, customer, jobType, person, truck }

class CsEditable {
  const CsEditable(this.field, this.label, this.kind, this.read, {this.maxLength = 0, this.jobOnly = false});

  /// The server's field name, as PATCH `/fields` takes it.
  final String field;
  final String label;
  final CsFieldKind kind;

  /// The value as shown (a name for a reference).
  final String? Function(CsRow) read;
  final int maxLength;

  /// Only a job has it (kept in CsJobDetail), not an enquiry.
  final bool jobOnly;
}

final List<CsEditable> csEditableFields = [
  CsEditable('customerRefId', 'Customer', CsFieldKind.customer, (r) => r.customer),
  CsEditable('jobMasterRefId', 'Job type', CsFieldKind.jobType, (r) => r.jobType),
  CsEditable('employeeRefId', 'Owner', CsFieldKind.person, (r) => r.owner),
  CsEditable('loadingvesselname', 'Vessel', CsFieldKind.text, (r) => r.vessel, maxLength: 200),
  CsEditable('sPort', 'Port', CsFieldKind.text, (r) => r.port, maxLength: 200),
  CsEditable('offvesselname', 'Off vessel', CsFieldKind.text, (r) => r.offVessel, maxLength: 200),
  CsEditable('oPort', 'Off port', CsFieldKind.text, (r) => r.offPort, maxLength: 200),
  CsEditable('eta', 'ETA', CsFieldKind.dateTime, (r) => csShortDateTime(r.eta)),
  CsEditable('etb', 'ETB', CsFieldKind.dateTime, (r) => csShortDateTime(r.etb)),
  CsEditable('etd', 'ETD', CsFieldKind.dateTime, (r) => csShortDateTime(r.etd)),
  // owner 2026-12-09: the Off Vessel tab's times are typed on the board too (any job, any status)
  CsEditable('oeta', 'Off ETA', CsFieldKind.dateTime, (r) => csShortDateTime(r.offEta)),
  CsEditable('oetb', 'Off ETB', CsFieldKind.dateTime, (r) => csShortDateTime(r.offEtb)),
  CsEditable('oetd', 'Off ETD', CsFieldKind.dateTime, (r) => csShortDateTime(r.offEtd)),
  CsEditable('pickupDate', 'Collection', CsFieldKind.dateTime, (r) => csShortDateTime(r.pickupDate)),
  CsEditable('deliveryDate', 'Delivery', CsFieldKind.dateTime, (r) => csShortDateTime(r.deliveryDate)),
  CsEditable('quantity', 'Cargo', CsFieldKind.text, (r) => r.quantity, maxLength: 100),
  CsEditable('totalWeight', 'Weight', CsFieldKind.text, (r) => r.totalWeight, maxLength: 100),
  CsEditable('awbNo', 'AWB', CsFieldKind.text, (r) => r.awbNo, maxLength: 100),
  CsEditable('truckRefid', 'Truck', CsFieldKind.truck, (r) => r.truck),
  CsEditable('zb', 'ZB', CsFieldKind.text, (r) => r.zb, maxLength: 50),
  CsEditable('portChargesRef', 'Port chrg PO', CsFieldKind.text, (r) => r.portChargesRef, maxLength: 200),
  CsEditable('boatPo', 'Boat PO', CsFieldKind.text, (r) => r.boatPo, maxLength: 100, jobOnly: true),
  CsEditable('supply', 'Berth / Boat', CsFieldKind.text, (r) => r.supply, maxLength: 100, jobOnly: true),
  CsEditable('remarks', 'Remarks', CsFieldKind.text, (r) => r.remarks, maxLength: 300),
  CsEditable('remarks1', 'Reference', CsFieldKind.text, (r) => r.remarks1, maxLength: 300),
];

/// The current id of a reference field, so a picker can mark it.
int? referenceIdOf(CsRow row, String field) => switch (field) {
      'customerRefId' => row.customerId,
      'jobMasterRefId' => row.jobTypeId,
      'employeeRefId' => row.employeeId,
      'truckRefid' => row.truckId,
      _ => null,
    };

/// The current date-time of a date field.
DateTime? dateTimeOf(CsRow row, String field) => switch (field) {
      'eta' => row.eta,
      'etb' => row.etb,
      'etd' => row.etd,
      'oeta' => row.offEta,
      'oetb' => row.offEtb,
      'oetd' => row.offEtd,
      'pickupDate' => row.pickupDate,
      'deliveryDate' => row.deliveryDate,
      _ => null,
    };

/// The text a date-time field takes: "2026-11-20 07:00" (the server's `BoardField.dateTime`).
String csFieldDateTime(DateTime value) => DateFormat('yyyy-MM-dd HH:mm').format(value);

/// "20/11 07:00" on a card; null for nothing.
String? csShortDateTime(DateTime? value) {
  if (value == null) return null;
  return value.hour == 0 && value.minute == 0
      ? DateFormat('dd/MM').format(value)
      : DateFormat('dd/MM HH:mm').format(value);
}

/// "20/11/2026 07:00" in the history.
String csLongDateTime(DateTime? value) => value == null ? '' : DateFormat('dd/MM/yyyy HH:mm').format(value);

/// "20 Nov" for a yyyy-MM-dd follow-up or due date.
String csShortDay(String? day) {
  if (day == null) return '';
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('d MMM').format(d);
}

/// An extra field's stored value as shown: a tick "Yes", a date "20 Nov", else the text.
String extraDisplay(CsField field, String? value) {
  final v = value ?? '';
  if (v.isEmpty) return '';
  if (field.type == 'TICK') return v == '1' ? 'Yes' : '';
  if (field.type == 'DATE') return csShortDay(v);
  return v;
}

// ─── history ─────────────────────────────────────────────────────────────────

const Map<String, String> csEventLabels = {
  'COLLECTED': 'Cargo collected',
  'AT_WAREHOUSE': 'At warehouse',
  'ONBOARD_DONE': 'On board done',
  'FILES_SENT': 'Job files sent',
  'POD_SENT': 'POD sent',
  'BILLED': 'Billed',
  'NOTE': 'Note',
  'STATUS': 'Status changed',
  'FIELD': 'Edited',
  'FROM_ENQUIRY': 'Linked from enquiry',
  'ENQUIRY_UNLINKED': 'Enquiry link removed',
  'CREATED': 'Enquiry typed',
  'CANCELLED': 'Enquiry cancelled',
  'CONFIRMED': 'Became a job',
  'UNLINKED': 'Job link removed',
  'ZB_REQUESTED': 'ZB requested',
  'ZB_WRITTEN': 'ZB written to the job',
};

String timelineTitle(CsTimelineEntry e) => csEventLabels[e.eventType] ?? e.eventType;

String timelineText(CsTimelineEntry e) {
  if (e.eventType == 'FIELD') {
    final from = e.fromValue ?? '';
    final to = e.toValue ?? '';
    final change = from.isEmpty ? (to.isEmpty ? 'cleared' : to) : '$from → ${to.isEmpty ? '(empty)' : to}';
    final text = '${e.fieldName ?? 'field'}: $change';
    return e.note == null ? text : '$text (${e.note})';
  }
  if (e.eventType == 'STATUS') return 'Status → ${e.note ?? e.toValue ?? ''}';
  if (e.eventType == 'FROM_ENQUIRY') return 'Enquiry #${e.toValue ?? ''}${e.note == null ? '' : ' (${e.note})'}';
  if (e.eventType == 'ENQUIRY_UNLINKED') return 'Enquiry #${e.fromValue ?? ''} sent back to the board';
  return e.note ?? '';
}

// ─── to-dos ──────────────────────────────────────────────────────────────────

/// Open to-dos first (due date, oldest first; no date last), then done ones.
List<CsTodo> sortTodos(List<CsTodo> todos) => [...todos]..sort((a, b) {
    if (a.done != b.done) return a.done ? 1 : -1;
    final da = a.dueDate ?? '9999';
    final db = b.dueDate ?? '9999';
    final byDate = da.compareTo(db);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });

/// "WXY 1234 · ANBALAGAN · trip 2 · RTI000010845" (what is known), as the web board's hover window.
String csTruckLine(CsPlanTruck p) => [
      p.truck ?? 'No truck yet',
      if (p.driver != null) p.driver!,
      if (p.tripNo != null && p.tripNo! > 0) 'trip ${p.tripNo}',
      if (p.rtiNo != null) p.rtiNo!,
    ].join(' · ');

/// "Plan PL0026 of 26/11 for pickup 27/11".
String csPlanLine(CsPlanTruck p) {
  String day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  return [
    'Plan ${p.planNo ?? ''}'.trim(),
    if (p.planDate != null) 'of ${day(p.planDate!)}',
    if (p.pickupDay != null) 'for pickup ${day(p.pickupDay!)}',
  ].join(' ');
}
