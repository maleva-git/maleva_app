import 'package:maleva/core/utils/json_read.dart';

DateTime? _time(dynamic value) {
  final text = JsonRead.string(value).trim();
  if (text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  // The old system stores "no date" as 1900.
  return parsed == null || parsed.year <= 1900 ? null : parsed;
}

String _two(int n) => n.toString().padLeft(2, '0');
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// `15 Nov 08:00`; `-` when there is no time.
/// `11 Nov` for one day, `11 Nov - 14 Nov` for more.
String vesselDayRange(DateTime from, DateTime to) {
  String day(DateTime t) => '${t.day} ${_months[t.month - 1]}';
  return day(from) == day(to) && from.year == to.year ? day(from) : '${day(from)} - ${day(to)}';
}

/// `3 Nov 2026`, with the year: an old job of last year must be seen as old.
String vesselDay(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';

String vesselTime(DateTime? t) => t == null ? '-' : '${t.day} ${_months[t.month - 1]} ${_two(t.hour)}:${_two(t.minute)}';

/// The time as Java reads it (`2026-11-15T08:00:00`), or null to clear it.
String? javaTime(DateTime? t) =>
    t == null ? null : '${t.year}-${_two(t.month)}-${_two(t.day)}T${_two(t.hour)}:${_two(t.minute)}:00';

bool sameMinute(DateTime? a, DateTime? b) =>
    a == null || b == null ? a == b : a.difference(b).inMinutes == 0 && a.minute == b.minute;

/// One row of Vessel Schedule (`GET /api/vessel-entries`), with Java's field names.
class VesselRow {
  const VesselRow({
    required this.id,
    required this.vesselName,
    required this.scn,
    required this.port,
    this.eta,
    this.etb,
    this.etd,
    this.jobNo = '',
    this.updatedAt,
    this.jobCount = 0,
    this.portSource = '',
    this.portEta,
    this.portEtd,
    this.etaDiffers = const [],
    this.statusName = '',
    this.officerNames = const [],
  });

  factory VesselRow.fromJson(Map<String, dynamic> j) {
    final port = j['portTime'] is Map ? JsonRead.map(j['portTime']) : const <String, dynamic>{};
    return VesselRow(
      id: JsonRead.integer(j['id']),
      vesselName: JsonRead.string(j['vesselName']),
      scn: JsonRead.string(j['scn']),
      port: JsonRead.string(j['port']),
      eta: _time(j['eta']),
      etb: _time(j['etb']),
      etd: _time(j['etd']),
      jobNo: JsonRead.string(j['jobNo']),
      updatedAt: _time(j['updatedAt']),
      jobCount: JsonRead.integer(j['jobCount']),
      portSource: JsonRead.string(port['source']),
      portEta: _time(port['eta']),
      portEtd: _time(port['etd']),
      etaDiffers: [
        for (final job in JsonRead.listOfMaps(j['etaDiffers']))
          if (JsonRead.integer(job['saleOrderId']) > 0) VesselJobDiff.fromJson(job),
      ],
      statusName: JsonRead.integer(j['statusId']) > 0 ? JsonRead.string(j['statusName']).trim() : '',
      officerNames: [
        for (final officer in JsonRead.listOfMaps(j['officers']))
          if (JsonRead.integer(officer['id']) > 0)
            JsonRead.string(officer['name']).trim().isEmpty
                ? 'Employee ${JsonRead.integer(officer['id'])}'
                : JsonRead.string(officer['name']).trim(),
      ],
    );
  }

  /// The job status picked for the vessel on the web page; '' when none. Read only here: a save from the app
  /// does not send a status, and the server then keeps the one the row has.
  final String statusName;

  /// The boarding officers picked for the vessel on the web page (owner 2026-11-16), in order; empty when none.
  /// Read only here: a save from the app does not send officers, and the server then keeps the row's.
  final List<String> officerNames;

  /// Each officer's boarding pay by how many board (the job's rule): 1 = RM 50, 2 = RM 30, 3 = RM 20; 0 for none.
  int get boardingRate => switch (officerNames.length) { 0 => 0, 1 => 50, 2 => 30, _ => 20 };

  final int id;
  final String vesselName;
  final String scn;
  final String port;
  final DateTime? eta;
  final DateTime? etb;
  final DateTime? etd;
  final String jobNo;
  final DateTime? updatedAt;
  final int jobCount;

  /// The port's own schedule for the row's SCN: PTP, WESTPORTS or MMSW; '' when the port does not list it.
  final String portSource;
  final DateTime? portEta;
  final DateTime? portEtd;

  /// Open jobs of the row's voyage whose own ETA is not the row's: changed on the job (Vessel Planning, job screen).
  final List<VesselJobDiff> etaDiffers;

  /// The port shows another arrival or departure than the row.
  bool get portDiffers =>
      (portEta != null && !sameMinute(portEta, eta)) || (portEtd != null && !sameMinute(portEtd, etd));

  String get portName => const {'PTP': 'PTP', 'WESTPORTS': 'Westports', 'MMSW': 'MMSW'}[portSource] ?? 'Port';

  /// The whole row as the save wants it, with these times and SCN.
  Map<String, dynamic> toSave({required String scn, DateTime? eta, DateTime? etb, DateTime? etd}) => {
        'id': id,
        'vesselName': vesselName,
        'scn': scn.trim(),
        'port': port.trim().isEmpty ? null : port.trim(),
        'eta': javaTime(eta),
        'etb': javaTime(etb),
        'etd': javaTime(etd),
        'jobNo': jobNo.trim().isEmpty ? null : jobNo.trim(),
      };
}

/// A job whose ETA was changed on the job and no longer is the vessel row's (`etaDiffers` of the list).
class VesselJobDiff {
  const VesselJobDiff({required this.saleOrderId, required this.jobNo, this.leg = '', this.eta, this.picName = ''});

  factory VesselJobDiff.fromJson(Map<String, dynamic> j) => VesselJobDiff(
        saleOrderId: JsonRead.integer(j['saleOrderId']),
        jobNo: JsonRead.string(j['jobNo']),
        leg: JsonRead.string(j['leg']),
        eta: _time(j['eta']),
        picName: JsonRead.string(j['picName']),
      );

  final int saleOrderId;
  final String jobNo;
  final String leg;
  final DateTime? eta;
  final String picName;

  String get legName => leg == 'OFF' ? 'Off' : 'Loading';
}

/// One open job leg on a row's vessel (`GET /api/vessel-entries/{id}/job-legs`).
class VesselJobLeg {
  const VesselJobLeg({
    required this.saleOrderId,
    required this.jobNo,
    required this.leg,
    this.scn = '',
    this.eta,
    this.status = '',
    this.picName = '',
    this.sameVoyage = false,
    this.saleDate,
  });

  factory VesselJobLeg.fromJson(Map<String, dynamic> j) => VesselJobLeg(
        saleOrderId: JsonRead.integer(j['saleOrderId']),
        jobNo: JsonRead.string(j['jobNo']),
        leg: JsonRead.string(j['leg']),
        scn: JsonRead.string(j['scn']),
        eta: _time(j['eta']),
        status: JsonRead.string(j['status']),
        picName: JsonRead.string(j['picName']),
        sameVoyage: JsonRead.boolean(j['sameVoyage']),
        saleDate: _time(j['saleDate']),
      );

  /// The sale order's date; null when the answer has none.
  final DateTime? saleDate;

  final int saleOrderId;
  final String jobNo;
  final String leg;
  final String scn;
  final DateTime? eta;
  final String status;
  final String picName;

  /// The leg belongs to the row's own vessel call: it starts ticked.
  final bool sameVoyage;

  String get key => '$saleOrderId|$leg';
  String get legName => leg == 'OFF' ? 'Off vessel' : 'Loading vessel';
  Map<String, dynamic> toRef() => {'saleOrderId': saleOrderId, 'leg': leg};
}

/// One change of a row's times (`GET /api/vessel-entries/{id}/history`).
class VesselHistoryRow {
  const VesselHistoryRow({this.oldEta, this.newEta, this.oldEtb, this.newEtb, this.oldEtd, this.newEtd,
      this.reason = '', this.jobsChanged = 0, this.changedByName = '', this.changedAt});

  factory VesselHistoryRow.fromJson(Map<String, dynamic> j) => VesselHistoryRow(
        oldEta: _time(j['oldEta']),
        newEta: _time(j['newEta']),
        oldEtb: _time(j['oldEtb']),
        newEtb: _time(j['newEtb']),
        oldEtd: _time(j['oldEtd']),
        newEtd: _time(j['newEtd']),
        reason: JsonRead.string(j['reason']),
        jobsChanged: JsonRead.integer(j['jobsChanged']),
        changedByName: JsonRead.string(j['changedByName']),
        changedAt: _time(j['changedAt']),
      );

  final DateTime? oldEta, newEta, oldEtb, newEtb, oldEtd, newEtd;
  final String reason;
  final int jobsChanged;
  final String changedByName;
  final DateTime? changedAt;

  /// "ETA 15 Nov 08:00 → 17 Nov 06:30", one text per time that changed.
  List<String> get lines => changeLines(oldEta, newEta, oldEtb, newEtb, oldEtd, newEtd);
}

List<String> changeLines(DateTime? oldEta, DateTime? newEta, DateTime? oldEtb, DateTime? newEtb, DateTime? oldEtd, DateTime? newEtd) => [
      if (newEta != null) 'ETA ${vesselTime(oldEta)} → ${vesselTime(newEta)}',
      if (newEtb != null) 'ETB ${vesselTime(oldEtb)} → ${vesselTime(newEtb)}',
      if (newEtd != null) 'ETD ${vesselTime(oldEtd)} → ${vesselTime(newEtd)}',
    ];

/// A changed vessel time on one job leg, waiting to be marked Seen (`GET /api/vessel-time-changes/open`).
class VesselTimeChange {
  const VesselTimeChange({
    required this.id,
    required this.vesselEntryId,
    required this.vesselName,
    required this.saleOrderId,
    required this.jobNo,
    this.picName = '',
    this.oldEta,
    this.newEta,
    this.oldEtb,
    this.newEtb,
    this.oldEtd,
    this.newEtd,
    this.changedByName = '',
    this.changedAt,
    this.reason = '',
    this.mine = false,
    this.canMarkSeen = false,
    this.forLeader = false,
  });

  factory VesselTimeChange.fromJson(Map<String, dynamic> j) => VesselTimeChange(
        id: JsonRead.integer(j['id']),
        vesselEntryId: JsonRead.integer(j['vesselEntryId']),
        vesselName: JsonRead.string(j['vesselName']),
        saleOrderId: JsonRead.integer(j['saleOrderId']),
        jobNo: JsonRead.string(j['jobNo']),
        picName: JsonRead.string(j['picName']),
        oldEta: _time(j['oldEta']),
        newEta: _time(j['newEta']),
        oldEtb: _time(j['oldEtb']),
        newEtb: _time(j['newEtb']),
        oldEtd: _time(j['oldEtd']),
        newEtd: _time(j['newEtd']),
        changedByName: JsonRead.string(j['changedByName']),
        changedAt: _time(j['changedAt']),
        reason: JsonRead.string(j['reason']),
        mine: JsonRead.boolean(j['mine']),
        canMarkSeen: JsonRead.boolean(j['canMarkSeen']),
        forLeader: JsonRead.boolean(j['forLeader']),
      );

  final int id;
  final int vesselEntryId;
  final String vesselName;
  final int saleOrderId;
  final String jobNo;
  final String picName;
  final DateTime? oldEta, newEta, oldEtb, newEtb, oldEtd, newEtd;
  final String changedByName;
  final DateTime? changedAt;
  final String reason;

  /// I am the job's person in charge.
  final bool mine;

  /// I may press Seen (person in charge, or Super Admin).
  final bool canMarkSeen;

  /// Shown to me as team leader: the person in charge has not seen it.
  final bool forLeader;

  List<String> get lines => changeLines(oldEta, newEta, oldEtb, newEtb, oldEtd, newEtd);
}

/// One vessel's changes shown together: mine, or one of my people's.
class TimeChangeGroup {
  TimeChangeGroup(this.changes);
  final List<VesselTimeChange> changes;

  VesselTimeChange get first => changes.first;
  bool get mine => first.mine;
  List<int> get seenIds => [for (final c in changes) if (c.canMarkSeen) c.id];
  String get jobs => {for (final c in changes) c.jobNo}.join(', ');
}

/// My changes first, then the ones my people have not seen; one group per vessel row and person.
List<TimeChangeGroup> groupTimeChanges(List<VesselTimeChange> all) {
  final groups = <String, List<VesselTimeChange>>{};
  for (final c in all.where((c) => c.mine)) {
    groups.putIfAbsent('me|${c.vesselEntryId}', () => []).add(c);
  }
  for (final c in all.where((c) => !c.mine && c.forLeader)) {
    groups.putIfAbsent('${c.picName}|${c.vesselEntryId}', () => []).add(c);
  }
  return [for (final g in groups.values) TimeChangeGroup(g)];
}

enum VesselFilter {
  all('All'),
  today('Today'),
  next3('Next 3 days'),
  week('This week'),
  notSeen('Not seen'),
  jobDiffers('Job ETA differs'),
  portDiffers('Port differs'),
  noScn('No SCN');

  const VesselFilter(this.label);
  final String label;
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

bool _etaWithin(VesselRow r, DateTime now, int days) {
  final eta = r.eta;
  // no ETA yet: it can arrive on any day, so the day filters keep it (owner 2026-11-13)
  if (eta == null) return true;
  final from = _day(now);
  return !eta.isBefore(from) && eta.isBefore(from.add(Duration(days: days + 1)));
}

bool vesselMatches(VesselRow r, VesselFilter f, DateTime now, Set<int> notSeenIds) => switch (f) {
      VesselFilter.all => true,
      VesselFilter.today => _etaWithin(r, now, 0),
      VesselFilter.next3 => _etaWithin(r, now, 3),
      VesselFilter.week => _etaWithin(r, now, 7),
      VesselFilter.notSeen => notSeenIds.contains(r.id),
      VesselFilter.jobDiffers => r.etaDiffers.isNotEmpty,
      VesselFilter.portDiffers => r.portDiffers,
      VesselFilter.noScn => r.scn.trim().isEmpty,
    };

/// Working order, as the web page: coming vessels nearest first, then no ETA, then past vessels latest first.
List<VesselRow> sortVessels(List<VesselRow> rows, DateTime now) {
  final today = _day(now);
  int group(VesselRow r) => r.eta == null ? 1 : (r.eta!.isBefore(today) ? 2 : 0);
  final indexed = [for (var i = 0; i < rows.length; i++) (i, rows[i])];
  indexed.sort((a, b) {
    final g = group(a.$2).compareTo(group(b.$2));
    if (g != 0) return g;
    if (a.$2.eta != null && b.$2.eta != null) {
      final byEta = group(a.$2) == 2 ? b.$2.eta!.compareTo(a.$2.eta!) : a.$2.eta!.compareTo(b.$2.eta!);
      if (byEta != 0) return byEta;
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
}

/// The port filter's value for "rows with no port chosen".
const noPort = '(no port)';

/// The row is of this port ('' = every port).
bool vesselOfPort(VesselRow r, String port) => port.isEmpty || (r.port.trim().isEmpty ? noPort : r.port.trim()) == port;

/// The ports the rows use, by name, each with how many rows; "no port" last when some rows have none.
List<({String value, String label, int count})> vesselPortOptions(List<VesselRow> rows) {
  final counts = <String, int>{};
  for (final r in rows) {
    final port = r.port.trim().isEmpty ? noPort : r.port.trim();
    counts[port] = (counts[port] ?? 0) + 1;
  }
  final names = counts.keys.where((p) => p != noPort).toList()..sort();
  return [
    for (final name in names) (value: name, label: name, count: counts[name]!),
    if (counts.containsKey(noPort)) (value: noPort, label: 'No port', count: counts[noPort]!),
  ];
}

/// A vessel often comes a few days before or after its ETA: this many days around the dates count as "near".
const nearDays = 7;

/// Why a vessel belongs to the ETA days: its own ETA; the port's ETA; a job's ETA (changed on the job, not on the
/// vessel); or its ETA is up to [nearDays] days around. So a vessel that came early, its ETA not updated yet, is
/// still found by the day it really came.
enum EtaRangeReason { eta, port, job, noEta, near }

bool _dayIn(DateTime? t, DateTime from, DateTime to) => t != null && !_day(t).isBefore(_day(from)) && !_day(t).isAfter(_day(to));

/// The reason the row is in the days [from]..[to] (both counted), or null when it is not.
EtaRangeReason? etaRangeReason(VesselRow r, DateTime from, DateTime to) {
  if (_dayIn(r.eta, from, to)) return EtaRangeReason.eta;
  if (_dayIn(r.portEta, from, to)) return EtaRangeReason.port;
  if (r.etaDiffers.any((job) => _dayIn(job.eta, from, to))) return EtaRangeReason.job;
  // no ETA yet (owner 2026-11-13): it can arrive on any day, so it is always shown
  if (r.eta == null) return EtaRangeReason.noEta;
  const near = Duration(days: nearDays);
  return _dayIn(r.eta, _day(from).subtract(near), _day(to).add(near)) ? EtaRangeReason.near : null;
}

/// The row is shown for the ETA days; no days chosen = every row. Near rows only when asked for.
bool vesselInEtaRange(VesselRow r, DateTime? from, DateTime? to, {bool withNear = false}) {
  if (from == null || to == null) return true;
  final reason = etaRangeReason(r, from, to);
  return reason != null && (withNear || reason != EtaRangeReason.near);
}

List<VesselRow> filterVessels(List<VesselRow> rows, VesselFilter f, String search, DateTime now, Set<int> notSeenIds,
    {String port = '', DateTime? etaFrom, DateTime? etaTo, bool withNear = false}) {
  final term = search.trim().toLowerCase();
  return [
    for (final r in sortVessels(rows, now))
      if (vesselOfPort(r, port) &&
          vesselInEtaRange(r, etaFrom, etaTo, withNear: withNear) &&
          vesselMatches(r, f, now, notSeenIds) &&
          (term.isEmpty || [r.vesselName, r.scn, r.port, r.jobNo].any((t) => t.toLowerCase().contains(term))))
        r,
  ];
}

/// A vessel arrives (ETA), berths (ETB), then leaves (ETD): the first time out of that order, or null.
String? timeOrderIssue(DateTime? eta, DateTime? etb, DateTime? etd) {
  if (eta != null && etb != null && etb.isBefore(eta)) return 'ETB is before ETA';
  if (etb != null && etd != null && etd.isBefore(etb)) return 'ETD is before ETB';
  if (eta != null && etd != null && etd.isBefore(eta)) return 'ETD is before ETA';
  return null;
}

/// Why a vessel's time changes; the same list as the web page.
const changeReasons = ['Port delay', 'Vessel delay', 'Berth congestion', 'Weather', 'Schedule update', 'Wrong entry corrected', 'Other'];

/// The quick shift buttons, in hours.
const quickShifts = [(-24, '−1d'), (-6, '−6h'), (6, '+6h'), (12, '+12h'), (24, '+1d')];
