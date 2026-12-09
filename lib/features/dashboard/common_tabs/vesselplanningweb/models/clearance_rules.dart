import 'package:maleva/core/vessel_changes/vessel_changes_models.dart';

import 'vesselplanningweb_model.dart';

/// The rules of the Cargo Clearance phone screen (OpenSpec change cargo-clearance-phone-view). Pure Dart, no
/// Flutter: the screen only draws what these return. They mirror the web's `vessel-planning/model`
/// (`vesselGroups.ts`, `rowPorts.ts`, `quickDates.ts`, `etaFlags.ts`).

// ---------------------------------------------------------------------------------------------------- times

final RegExp _isoTime = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2}))?');
final RegExp _dayFirstTime = RegExp(r'^(\d{2})[/-](\d{2})[/-](\d{4})(?:[ T](\d{2}):(\d{2}))?');

/// A vessel time as the server sends it ("2026-11-19 12:00:00", with a T, or day first "19/11/2026 12:00");
/// null for none, for other text, and for the old 1900 "no date".
DateTime? clearanceTime(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return null;
  final iso = _isoTime.firstMatch(text);
  final dayFirst = iso == null ? _dayFirstTime.firstMatch(text) : null;
  final m = iso ?? dayFirst;
  if (m == null) return null;
  final year = int.parse(iso != null ? m[1]! : m[3]!);
  final day = int.parse(iso != null ? m[3]! : m[1]!);
  if (year <= 1900) return null;
  return DateTime(year, int.parse(m[2]!), day, int.parse(m[4] ?? '0'), int.parse(m[5] ?? '0'));
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "12:00".
String clockText(DateTime at) => '${_two(at.hour)}:${_two(at.minute)}';

/// "19-11 12:00".
String dayClockText(DateTime at) => '${_two(at.day)}-${_two(at.month)} ${clockText(at)}';

/// The clock alone when [at] is on [day], else the day and the clock: a list for today stays short.
String timeOn(DateTime at, DateTime day) =>
    at.year == day.year && at.month == day.month && at.day == day.day ? clockText(at) : dayClockText(at);

/// How far [to] is from [from], in words: "2h 15m later", "45m earlier", "1d 3h later"; "" for the same minute.
String deltaText(DateTime from, DateTime to) {
  final minutes = to.difference(from).inMinutes;
  if (minutes == 0) return '';
  final abs = minutes.abs();
  final days = abs ~/ 1440, hours = (abs % 1440) ~/ 60, mins = abs % 60;
  final parts = [if (days > 0) '${days}d', if (hours > 0) '${hours}h', if (mins > 0 && days == 0) '${mins}m'];
  return '${parts.join(' ')} ${minutes > 0 ? 'later' : 'earlier'}';
}

/// One vessel's three times on a job.
class LegTimes {
  const LegTimes(this.eta, this.etb, this.etd);

  final DateTime? eta;
  final DateTime? etb;
  final DateTime? etd;

  /// When the vessel is worked: its ETA, else its ETB (the web's order rule).
  DateTime? get lead => eta ?? etb;
}

String _first(String a, String b) => a.trim().isNotEmpty ? a : b;

/// The loading vessel's times: the `S*` value, else the plain one, as the Sale Order Update sheet reads them.
LegTimes loadingTimes(VesselPlanningWebModel job) => LegTimes(clearanceTime(_first(job.seta, job.eta)),
    clearanceTime(_first(job.setb, job.etb)), clearanceTime(_first(job.setd, job.etd)));

/// The off vessel's times.
LegTimes offTimes(VesselPlanningWebModel job) => LegTimes(clearanceTime(_first(job.soeta, job.oeta)),
    clearanceTime(_first(job.soetb, job.oetb)), clearanceTime(_first(job.soetd, job.oetd)));

// ------------------------------------------------------------------------------------------------- vessels

/// One spelling per vessel or port: trimmed, upper case, single spaces.
String nameKey(String? name) => (name ?? '').trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

/// What a vessel does for a job.
enum ClearanceSide { loading, off, none }

const String noVesselName = 'No vessel';

/// One job listed under one vessel. A vessel-to-vessel job has two lines that hold the SAME [job] object, so its
/// tick, its update and its saved row stay one.
class VesselLine {
  const VesselLine({required this.job, required this.side, this.other = ''});

  final VesselPlanningWebModel job;
  final ClearanceSide side;

  /// For a vessel-to-vessel job, the other vessel: "to MSC ANNA 21-11 15:30" / "from KOTA LAYANG 19-11 07:00".
  final String other;
}

/// A vessel with its jobs.
class VesselGroup {
  VesselGroup({required this.key, required this.name});

  final String key;
  final String name;

  /// 1, 2, 3 in vessel time order; 0 for "No vessel".
  int number = 0;
  DateTime? eta;
  DateTime? etb;
  DateTime? etd;
  int loading = 0;
  int off = 0;
  final List<VesselLine> lines = [];

  int get jobs => lines.length;

  /// What orders the vessels: the earliest ETA of its jobs, else the earliest ETB.
  DateTime? get time => eta ?? etb;

  /// Every job of the vessel is done (see [isDoneStatus]).
  bool get allDone => lines.isNotEmpty && lines.every((line) => isDoneStatus(line.job.jobStatus));
}

DateTime? _earlier(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isBefore(b) ? a : b);
DateTime? _later(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isAfter(b) ? a : b);

/// The words for a vessel-to-vessel job's other vessel, the same on every page and the PDF (owner 2026-11-19):
/// under the onboard work "Offload from EVER LYRIC on 15-11 08:00", under the offload "Then onboard MSC ANNA on
/// 20-11 09:00". The time is the other vessel's ETA, else its ETB.
String otherVesselText(ClearanceSide thisSide, String otherName, LegTimes times) {
  final at = times.lead;
  final when = at == null ? '(no date)' : 'on ${dayClockText(at)}';
  final name = otherName.trim();
  return thisSide == ClearanceSide.off
      ? 'Then onboard ${name.isEmpty ? 'the loading vessel' : name} $when'
      : 'Offload from ${name.isEmpty ? 'the off vessel' : name} $when';
}

/// The jobs vessel by vessel, in vessel time order (undated vessels after dated ones, jobs with no vessel last).
/// Every job is on some line: under its loading vessel, under its off vessel, or under "No vessel".
List<VesselGroup> groupByVessel(List<VesselPlanningWebModel> jobs) {
  final groups = <String, VesselGroup>{};
  VesselGroup groupOf(String key, String name) => groups.putIfAbsent(key, () => VesselGroup(key: key, name: name));

  for (final job in jobs) {
    final loadKey = nameKey(job.loadingvesselname);
    final offKey = nameKey(job.offvesselname);
    final both = loadKey.isNotEmpty && offKey.isNotEmpty && loadKey != offKey;
    final load = loadingTimes(job);
    final off = offTimes(job);

    if (offKey.isNotEmpty) {
      final group = groupOf(offKey, job.offvesselname.trim());
      group
        ..eta = _earlier(group.eta, off.eta)
        ..etb = _earlier(group.etb, off.etb)
        ..etd = _later(group.etd, off.etd)
        ..off += 1;
      // the same vessel on both sides is one line, under its loading side below
      if (offKey != loadKey) {
        group.lines.add(VesselLine(
            job: job, side: ClearanceSide.off, other: both ? otherVesselText(ClearanceSide.off, job.loadingvesselname, load) : ''));
      }
    }
    if (loadKey.isNotEmpty) {
      final group = groupOf(loadKey, job.loadingvesselname.trim());
      group
        ..eta = _earlier(group.eta, load.eta)
        ..etb = _earlier(group.etb, load.etb)
        ..etd = _later(group.etd, load.etd)
        ..loading += 1
        ..lines.add(VesselLine(
            job: job, side: ClearanceSide.loading, other: both ? otherVesselText(ClearanceSide.loading, job.offvesselname, off) : ''));
    }
    if (loadKey.isEmpty && offKey.isEmpty) {
      groupOf('', noVesselName).lines.add(VesselLine(job: job, side: ClearanceSide.none));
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

/// The vessels with a name (the count on the Vessels tile; "No vessel" is not a vessel).
int vesselCount(List<VesselGroup> groups) => groups.where((g) => g.key.isNotEmpty).length;

// --------------------------------------------------------------------------------------------------- ports

/// The port to show for a job: the loading port, or the off vessel's port for an offland job.
String mainPort(VesselPlanningWebModel job) => job.sPort.trim().isNotEmpty ? job.sPort.trim() : job.oPort.trim();

class PortCount {
  PortCount(this.key, this.name);

  final String key;
  final String name;
  int jobs = 0;
}

/// The ports of these jobs by name, each job once per port (a vessel-to-vessel job at two ports counts at both).
List<PortCount> portCounts(List<VesselPlanningWebModel> jobs) {
  final counts = <String, PortCount>{};
  for (final job in jobs) {
    final ports = {nameKey(job.sPort): job.sPort.trim(), nameKey(job.oPort): job.oPort.trim()};
    ports.forEach((key, name) {
      if (key.isEmpty) return;
      counts.putIfAbsent(key, () => PortCount(key, name)).jobs += 1;
    });
  }
  return counts.values.toList()..sort((a, b) => a.key.compareTo(b.key));
}

bool isAtPort(VesselPlanningWebModel job, String portKey) =>
    nameKey(job.sPort) == portKey || nameKey(job.oPort) == portKey;

// ---------------------------------------------------------------------------------------------- quick days

enum QuickDay { today, tomorrow, threeDays, week }

const Map<QuickDay, String> quickDayLabels = {
  QuickDay.today: 'Today',
  QuickDay.tomorrow: 'Tomorrow',
  QuickDay.threeDays: '3 days',
  QuickDay.week: 'This week',
};

DateTime _dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// The days a quick button searches, as the web's: today; tomorrow; today and the next two days; Monday to Sunday
/// of this week.
({DateTime from, DateTime to}) quickRange(QuickDay key, DateTime now) {
  final today = _dayOf(now);
  DateTime plus(DateTime day, int days) => DateTime(day.year, day.month, day.day + days);
  switch (key) {
    case QuickDay.today:
      return (from: today, to: today);
    case QuickDay.tomorrow:
      return (from: plus(today, 1), to: plus(today, 1));
    case QuickDay.threeDays:
      return (from: today, to: plus(today, 2));
    case QuickDay.week:
      final monday = plus(today, -(today.weekday - DateTime.monday));
      return (from: monday, to: plus(monday, 6));
  }
}

/// The button matching these days, if any.
QuickDay? activeQuickDay(DateTime from, DateTime to, DateTime now) {
  for (final key in QuickDay.values) {
    final range = quickRange(key, now);
    if (range.from == _dayOf(from) && range.to == _dayOf(to)) return key;
  }
  return null;
}

// --------------------------------------------------------------------------------------------- ETA changed

/// The legs whose vessel time differs from the port schedule, by sale order id. Checks that do not differ are
/// left out.
Map<int, List<EtaCheck>> changedByJob(List<EtaCheck> checks) {
  final out = <int, List<EtaCheck>>{};
  for (final check in checks) {
    if (check.differs) out.putIfAbsent(check.saleOrderId, () => []).add(check);
  }
  return out;
}

/// The job's changed check for one side, if any.
EtaCheck? changeFor(Map<int, List<EtaCheck>> changed, VesselPlanningWebModel job, ClearanceSide side) {
  final checks = changed[job.saleOrderMasterRefId];
  if (checks == null || checks.isEmpty) return null;
  if (side == ClearanceSide.none) return checks.first;
  for (final check in checks) {
    if (check.isLoading == (side == ClearanceSide.loading)) return check;
  }
  return null;
}

/// A changed vessel time in words. [headline] is the port's time ("15:30"), [detail] the rest
/// ("was 13:15 · 2h 15m later").
class ChangeText {
  const ChangeText(this.what, this.headline, this.detail, this.portLabel);

  /// "ETA" or "ETD".
  final String what;
  final String headline;
  final String detail;
  final String portLabel;

  /// "Port changed the ETA: 15:30, was 13:15 (2h 15m later)".
  String get sentence {
    final was = detail.isEmpty ? '' : ', ${detail.replaceFirst(' · ', ' (')}${detail.contains(' · ') ? ')' : ''}';
    return '${portLabel.isEmpty ? 'Port' : portLabel} changed the $what: $headline$was';
  }
}

/// The words for a changed leg: its ETA when that differs, else its ETD. Null when the port's time cannot be read.
ChangeText? changeText(EtaCheck check, DateTime today) {
  final useEta = check.etaDiffers;
  final port = clearanceTime(useEta ? check.portEta : check.portEtd);
  if (port == null) return null;
  final current = clearanceTime(useEta ? check.currentEta : check.currentEtd);
  final parts = <String>[
    if (current != null) 'was ${timeOn(current, today)}',
    if (current != null && deltaText(current, port).isNotEmpty) deltaText(current, port),
  ];
  return ChangeText(useEta ? 'ETA' : 'ETD', timeOn(port, today), parts.join(' · '), check.portLabel ?? '');
}

// ------------------------------------------------------------------------------------------- done and now

/// A job whose work at the vessel is over. The statuses the web's "Hide Onboard Done" names, without Z-CANCEL.
bool isDoneStatus(String status) {
  final s = status.toUpperCase();
  return s.contains('DELIVERY DONE') ||
      s.contains('ONBOARD DONE') ||
      s.contains('COMPLET') ||
      s.contains('WAITING FOR POD') ||
      s.contains('WAITING FOR BILLING');
}

/// Is today among the searched days?
bool activeNowRange(DateTime now, DateTime from, DateTime to) {
  final today = _dayOf(now);
  return !today.isBefore(_dayOf(from)) && !today.isAfter(_dayOf(to));
}

/// Where the "Now" line goes: the index of the first vessel whose time is at or after [now]. Null when today is
/// outside the searched days, when no vessel has a time, or when the line would sit above the first vessel.
int? nowIndex(List<VesselGroup> groups, DateTime now, DateTime from, DateTime to) {
  if (!activeNowRange(now, from, to)) return null;
  final dated = groups.where((g) => g.time != null).length;
  if (dated == 0) return null;
  final index = groups.indexWhere((g) => g.time != null && !g.time!.isBefore(now));
  final at = index < 0 ? dated : index;
  return at == 0 ? null : at;
}

// -------------------------------------------------------------------------------------------------- search

/// The screen's search box: job number, job type, customer, ports, vessels, status, person in charge.
bool matchesSearch(VesselPlanningWebModel job, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [
    job.jobNo,
    job.jobName,
    job.customerName,
    job.sPort,
    job.oPort,
    job.vessel,
    job.loadingvesselname,
    job.offvesselname,
    job.jobStatus,
    job.picName,
  ].any((value) => value.toLowerCase().contains(q));
}
