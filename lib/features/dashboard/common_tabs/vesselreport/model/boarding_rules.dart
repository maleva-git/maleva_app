import '../../vesselplanningweb/models/clearance_rules.dart';
import '../../vesselplanningweb/models/vesselplanningweb_model.dart';

/// The rules of the boarding officer's VSL list (OpenSpec change boarding-vsl-officer-view). Pure Dart.
///
/// The officer is at the port: only the times on the job are used, never the port schedule. Every job loaded is
/// listed; a vessel-to-vessel job is listed under the vessel(s) of the day being viewed, so an offload done earlier
/// does not show again as today's work.

/// One row of `POST /api/dashboard/vessel-planning/{comId}` (camelCase keys) as the shared job model, so the
/// Cargo Clearance helpers read it. The raw row stays with the screen for the full update form.
VesselPlanningWebModel boardingJob(Map<String, dynamic> row) {
  String s(String key) => row[key]?.toString() ?? '';
  return VesselPlanningWebModel.fromJson({
    'Id': row['id'],
    'SaleOrderMasterRefId': row['saleOrderMasterRefId'],
    'JobNo': s('jobNo'),
    'JobName': s('jobName'),
    'JobStatus': s('jobStatus'),
    'JobDate': s('jobDate'),
    'CustomerName': s('customerName'),
    'EmployeeName': s('employeeName'),
    'Remarks': s('remarks'),
    'pkg': s('pkg'),
    'SETA': s('seta'),
    'ETA': s('eta'),
    'SETB': s('setb'),
    'ETB': s('etb'),
    'SETD': s('setd'),
    'ETD': s('etd'),
    'SOETA': s('soeta'),
    'OETA': s('oeta'),
    'SOETB': s('soetb'),
    'OETB': s('oetb'),
    'SOETD': s('soetd'),
    'OETD': s('oetd'),
    'Loadingvesselname': s('loadingVesselName'),
    'Offvesselname': s('offVesselName'),
    'Vessel': s('vessel'),
    'OVessel': s('oVessel'),
    'SPort': s('sPort'),
    'OPort': s('oPort'),
    'SCN': s('oscn').isNotEmpty ? s('oscn') : s('scn'),
    'LSCN': s('lscn'),
    'AgentName': s('agentName'),
    'AgentPhone': s('agentPhone'),
    'OAgentName': s('oAgentName'),
    'OAgentPhone': s('oAgentPhone'),
    'PTW': s('ptw'),
    'LBoardingOfficerRefid': row['lBoardingOfficerRefId'],
    'LBoardingOfficer1Refid': row['lBoardingOfficer1RefId'],
    'LBoardingOfficer2Refid': row['lBoardingOfficer2RefId'],
    'LBoardingOfficerName': s('lBoardingOfficerName'),
    'LBoardingOfficerName1': s('lBoardingOfficerName1'),
    'LBoardingOfficerName2': s('lBoardingOfficerName2'),
    'OBoardingOfficerRefid': row['oBoardingOfficerRefId'],
    'OBoardingOfficer1Refid': row['oBoardingOfficer1RefId'],
    'OBoardingOfficer2Refid': row['oBoardingOfficer2RefId'],
    'OBoardingOfficerName': s('oBoardingOfficerName'),
    'OBoardingOfficerName1': s('oBoardingOfficerName1'),
    'OBoardingOfficerName2': s('oBoardingOfficerName2'),
    'SortBy': 0,
  });
}

/// One job of the officer's list with the server row the full update form reads.
class BoardingRow {
  const BoardingRow(this.job, this.row);

  final VesselPlanningWebModel job;
  final Map<String, dynamic> row;
}

/// The server's rows as ONE job each. The data call lists a job once per vessel leg (`vesselLeg` LOADING / OFF):
/// the OFF row carries the off vessel in `loadingVesselName` and an empty `offVesselName`. Read row by row, an
/// offland job looked like a loading job (wrong times, wrong Done status) and a vessel-to-vessel job came twice.
/// Here the rows of a job are joined: the loading vessel from its LOADING row, the off vessel from the LOADING row's
/// `offVesselName` or else the OFF row's `loadingVesselName`. A row without `vesselLeg` (older server) is a LOADING
/// row. The job order is the order the jobs first appear.
List<BoardingRow> boardingJobs(List<Map<String, dynamic>> rows) {
  final order = <Object>[];
  final loadRows = <Object, Map<String, dynamic>>{};
  final offRows = <Object, Map<String, dynamic>>{};
  for (final row in rows) {
    final id = row['saleOrderMasterRefId'] ?? row['id'] ?? row['jobNo'] ?? identityHashCode(row);
    final isOff = (row['vesselLeg']?.toString().trim().toUpperCase() ?? '') == 'OFF';
    if (!loadRows.containsKey(id) && !offRows.containsKey(id)) order.add(id);
    (isOff ? offRows : loadRows).putIfAbsent(id, () => row);
  }
  String text(Map<String, dynamic>? row, String key) => row?[key]?.toString().trim() ?? '';
  return [
    for (final id in order)
      () {
        final load = loadRows[id];
        final off = offRows[id];
        final merged = <String, dynamic>{...?off, ...?load};
        merged['loadingVesselName'] = text(load, 'loadingVesselName');
        merged['offVesselName'] =
            text(load, 'offVesselName').isNotEmpty ? text(load, 'offVesselName') : text(off, 'loadingVesselName');
        return BoardingRow(boardingJob(merged), merged);
      }()
  ];
}

DateTime _dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// A leg's day for choosing where a job is listed: its ETA, else ETB, else ETD.
DateTime? legDay(LegTimes times) => times.eta ?? times.etb ?? times.etd;

bool _hasVessel(String name) => name.trim().isNotEmpty;

/// The vessels a job is listed under for the officer on [viewDay]. A job with one vessel: that vessel. A
/// vessel-to-vessel job: each vessel whose day is [viewDay]; when neither is, the vessel whose day is nearer
/// (the loading vessel when both are undated or equally near). A job with no vessel: [ClearanceSide.none].
List<ClearanceSide> officerSides(VesselPlanningWebModel job, DateTime viewDay) {
  final hasLoad = _hasVessel(job.loadingvesselname);
  final hasOff = _hasVessel(job.offvesselname);
  if (!hasLoad && !hasOff) return const [ClearanceSide.none];
  if (hasLoad && hasOff && nameKey(job.loadingvesselname) == nameKey(job.offvesselname)) {
    return const [ClearanceSide.loading];
  }
  if (!hasOff) return const [ClearanceSide.loading];
  if (!hasLoad) return const [ClearanceSide.off];

  final day = _dayOf(viewDay);
  final load = legDay(loadingTimes(job));
  final off = legDay(offTimes(job));
  final loadToday = load != null && _dayOf(load) == day;
  final offToday = off != null && _dayOf(off) == day;
  if (loadToday || offToday) {
    return [if (offToday) ClearanceSide.off, if (loadToday) ClearanceSide.loading];
  }
  if (off == null) return const [ClearanceSide.loading];
  if (load == null) return const [ClearanceSide.off];
  final offGap = off.difference(day).abs();
  final loadGap = load.difference(day).abs();
  return [offGap < loadGap ? ClearanceSide.off : ClearanceSide.loading];
}

DateTime? _earlier(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isBefore(b) ? a : b);
DateTime? _later(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isAfter(b) ? a : b);

/// The officer's list: vessels in time order (undated after, "No vessel" last), each with its jobs. A
/// vessel-to-vessel line says the other vessel ("Then onboard X on 21-11 15:30" / "Offload from Y on 19-11 07:00").
List<VesselGroup> groupForOfficer(List<VesselPlanningWebModel> jobs, DateTime viewDay) {
  final groups = <String, VesselGroup>{};
  VesselGroup groupOf(String key, String name) => groups.putIfAbsent(key, () => VesselGroup(key: key, name: name));

  for (final job in jobs) {
    final both = _hasVessel(job.loadingvesselname) &&
        _hasVessel(job.offvesselname) &&
        nameKey(job.loadingvesselname) != nameKey(job.offvesselname);
    for (final side in officerSides(job, viewDay)) {
      switch (side) {
        case ClearanceSide.off:
          final times = offTimes(job);
          final group = groupOf(nameKey(job.offvesselname), job.offvesselname.trim());
          group
            ..eta = _earlier(group.eta, times.eta)
            ..etb = _earlier(group.etb, times.etb)
            ..etd = _later(group.etd, times.etd)
            ..off += 1
            ..lines.add(VesselLine(
                job: job,
                side: side,
                other: both ? otherVesselText(side, job.loadingvesselname, loadingTimes(job)) : ''));
        case ClearanceSide.loading:
          final times = loadingTimes(job);
          final group = groupOf(nameKey(job.loadingvesselname), job.loadingvesselname.trim());
          group
            ..eta = _earlier(group.eta, times.eta)
            ..etb = _earlier(group.etb, times.etb)
            ..etd = _later(group.etd, times.etd)
            ..loading += 1
            ..lines.add(VesselLine(
                job: job, side: side, other: both ? otherVesselText(side, job.offvesselname, offTimes(job)) : ''));
        case ClearanceSide.none:
          groupOf('', noVesselName).lines.add(VesselLine(job: job, side: side));
      }
    }
  }

  int rank(VesselGroup g) => g.key.isEmpty ? 2 : (g.time == null ? 1 : 0);
  final ordered = groups.values.toList()
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      final at = a.time, bt = b.time;
      if (at != null && bt != null) {
        final byTime = at.compareTo(bt);
        if (byTime != 0) return byTime;
      }
      return a.key.compareTo(b.key);
    });
  var number = 0;
  for (final group in ordered) {
    if (group.key.isNotEmpty) group.number = ++number;
  }
  return ordered;
}

/// Is the vessel's time before [today] (it goes under "Earlier days")?
bool isEarlier(VesselGroup group, DateTime today) {
  final at = group.time;
  return at != null && _dayOf(at).isBefore(_dayOf(today));
}

/// The summary over the jobs (each job once, whatever the number of lines it has).
({int jobs, int vessels, int toDo, int done}) officerCounts(List<VesselGroup> groups) {
  final jobs = <VesselPlanningWebModel>{for (final g in groups) for (final l in g.lines) l.job};
  final done = jobs.where((job) => isDoneStatus(job.jobStatus)).length;
  return (
    jobs: jobs.length,
    vessels: groups.where((g) => g.key.isNotEmpty).length,
    toDo: jobs.length - done,
    done: done,
  );
}

/// The job statuses a boarding user may set on a leg, as the old VSL edit sheet: offload 10 and 28, loading 7 and
/// 5 (a job with no vessel: loading's). Since 2026-11-19 every boarding officer may set the done status (owner);
/// before, an officer without the admin job could not set 28, 5 or 29.
List<int> allowedStatusIds(ClearanceSide side) => side == ClearanceSide.off ? [10, 28] : [7, 5];

/// The status the Done button sets: UNLOADING DONE (28) for an offload, DELIVERY DONE (5) otherwise.
int doneStatusId(ClearanceSide side) => side == ClearanceSide.off ? 28 : 5;

/// The first status of a leg's work, set when the officer starts it (owner 2026-11-19): the offload's "under
/// process" (10), the loading's "under progress" (7) - the first of the old VSL sheet's two statuses per leg.
int startStatusId(ClearanceSide side) => side == ClearanceSide.off ? 10 : 7;

/// Where the officer is on a leg: not started, started (the "under progress" status), or done.
enum LegStep { notStarted, started, done }

/// The leg's step from the job's status. The work goes in one order (owner 2026-11-19): first the start status,
/// then the done status. A vessel-to-vessel job in UNLOADING DONE has its loading not started yet.
LegStep legStep(ClearanceSide side, String status, Map<int, String> statuses) {
  if (legDone(side, status)) return LegStep.done;
  return statusIdOf(status, statuses) == startStatusId(side) ? LegStep.started : LegStep.notStarted;
}

/// The status the row's main button sets next: the start status first, then the done status.
int nextStatusId(ClearanceSide side, LegStep step) =>
    step == LegStep.notStarted ? startStatusId(side) : doneStatusId(side);

/// A status name in words for a button: "LOADING UNDER PROGRESS" -> "Loading under progress".
String statusWords(String name) {
  final words = name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
}

String _status(String status) => status.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

/// Is this leg's work over for the officer? The loading (or a job with no vessel) is over in DELIVERY DONE, LOADING
/// DONE or any later status ([isDoneStatus]). The offload is over in those and in UNLOADING DONE, which leaves a
/// vessel-to-vessel job's loading still to do.
bool legDone(ClearanceSide side, String status) {
  final s = _status(status);
  final loadingOver = isDoneStatus(s) || s == 'LOADING DONE';
  return side == ClearanceSide.off ? loadingOver || s == 'UNLOADING DONE' : loadingOver;
}

/// The officer's day: the vessels with work still to do on [viewDay], the work with no date on the job (shown at
/// the end, so nothing is lost), and how many of the day's jobs are already done. Work of other days is not shown
/// (owner 2026-11-19: the officer sees only that day's work).
class OfficerDay {
  const OfficerDay({required this.vessels, required this.noDate, required this.done});

  final List<VesselGroup> vessels;
  final List<VesselLine> noDate;
  final int done;

  int get toDo => {for (final g in vessels) for (final l in g.lines) l.job}.length + {for (final l in noDate) l.job}.length;
}

LegTimes? _legTimes(VesselLine line) => switch (line.side) {
      ClearanceSide.off => offTimes(line.job),
      ClearanceSide.loading => loadingTimes(line.job),
      ClearanceSide.none => null,
    };

OfficerDay officerDay(List<VesselPlanningWebModel> jobs, DateTime viewDay) {
  final day = _dayOf(viewDay);
  final vessels = <VesselGroup>[];
  final noDate = <VesselLine>[];
  final doneJobs = <VesselPlanningWebModel>{};
  for (final group in groupForOfficer(jobs, viewDay)) {
    final kept = <VesselLine>[];
    for (final line in group.lines) {
      final times = _legTimes(line);
      final at = times == null ? null : legDay(times);
      final done = legDone(line.side, line.job.jobStatus);
      if (at == null) {
        if (!done) noDate.add(line);
      } else if (_dayOf(at) == day) {
        if (done) {
          doneJobs.add(line.job);
        } else {
          kept.add(line);
        }
      }
    }
    if (kept.isEmpty) continue;
    final copy = VesselGroup(key: group.key, name: group.name)
      ..eta = group.eta
      ..etb = group.etb
      ..etd = group.etd
      ..loading = kept.where((l) => l.side == ClearanceSide.loading).length
      ..off = kept.where((l) => l.side == ClearanceSide.off).length;
    copy.lines.addAll(kept);
    vessels.add(copy);
  }
  var number = 0;
  for (final group in vessels) {
    group.number = ++number;
  }
  return OfficerDay(vessels: vessels, noDate: noDate, done: doneJobs.length);
}

/// The status name for the boarding mail, as the old boarding screen sent it ("<status> Done"), without doubling a
/// name that already ends in DONE.
String boardingMailStatus(String statusName) {
  final name = statusName.trim();
  return name.toUpperCase().endsWith('DONE') ? name : '$name Done';
}

/// The status id of a status name (case and spaces ignored); null when the list does not have it.
int? statusIdOf(String name, Map<int, String> statuses) {
  final key = name.trim().toUpperCase();
  if (key.isEmpty) return null;
  for (final entry in statuses.entries) {
    if (entry.value.trim().toUpperCase() == key) return entry.key;
  }
  return null;
}

/// The officers to send with a status-only save: the job's own, so the save keeps them.
({List<int> loading, List<int> off}) keptOfficers(VesselPlanningWebModel job) =>
    (loading: List<int>.of(job.loadingOfficerIds), off: List<int>.of(job.offOfficerIds));

/// The Pre Alert look-ahead ranges (owner 2026-11-19: "tomorrow, what vessels come").
enum AheadRange { tomorrow, next3, next7 }

const Map<AheadRange, String> aheadLabels = {
  AheadRange.tomorrow: 'Tomorrow',
  AheadRange.next3: 'Next 3 days',
  AheadRange.next7: 'Next 7 days',
};

/// The days a range covers, starting tomorrow.
List<DateTime> aheadDays(AheadRange range, DateTime now) {
  final count = switch (range) { AheadRange.tomorrow => 1, AheadRange.next3 => 3, AheadRange.next7 => 7 };
  return [for (var i = 1; i <= count; i++) DateTime(now.year, now.month, now.day + i)];
}

/// "Tomorrow · Fri 20 Nov", "Sat 21 Nov".
String aheadDayTitle(DateTime day, DateTime now) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final label = '${days[day.weekday - 1]} ${day.day} ${months[day.month - 1]}';
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  return _dayOf(day) == tomorrow ? 'Tomorrow · $label' : label;
}

/// "Thu 19 Nov": the day a chip or a message means, so the officer (and the office) can see the phone's date.
String shortDay(DateTime day) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${days[day.weekday - 1]} ${day.day} ${months[day.month - 1]}';
}

/// The days (ETA, else ETB, else ETD) of the open work that is not on [viewDay], earliest and latest; null when none.
({DateTime first, DateTime last})? otherWorkDays(List<VesselPlanningWebModel> jobs, DateTime viewDay) {
  final day = _dayOf(viewDay);
  DateTime? first, last;
  for (final job in jobs) {
    for (final side in officerSides(job, viewDay)) {
      if (side == ClearanceSide.none || legDone(side, job.jobStatus)) continue;
      final at = legDay(side == ClearanceSide.off ? offTimes(job) : loadingTimes(job));
      if (at == null || _dayOf(at) == day) continue;
      final d = _dayOf(at);
      if (first == null || d.isBefore(first)) first = d;
      if (last == null || d.isAfter(last)) last = d;
    }
  }
  return first == null ? null : (first: first, last: last!);
}
