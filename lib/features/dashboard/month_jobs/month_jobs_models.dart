import 'package:flutter/material.dart';
import 'package:maleva/core/utils/json_read.dart';

/// The month's jobs by status (change mjs1-month-jobs-by-status, the same Java API as the web: `GET
/// /api/dashboard/month-jobs/{comId}?type=1|2|3&month=yyyy-MM`, CEO + Super Admin). The models read the Java fields as
/// they are; the groupings are pure so the screen switches status / employee / customer without a new request.
class MonthJob {
  const MonthJob({
    required this.id,
    this.jobNo,
    this.saleDate,
    this.statusName,
    this.customerName,
    this.employeeName,
    this.invoiced = false,
  });

  factory MonthJob.fromJava(Map<String, dynamic> m) => MonthJob(
        id: JsonRead.integer(m['id']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
        saleDate: JsonRead.stringOrNull(m['saleDate']),
        statusName: JsonRead.stringOrNull(m['statusName']),
        customerName: JsonRead.stringOrNull(m['customerName']),
        employeeName: JsonRead.stringOrNull(m['employeeName']),
        invoiced: JsonRead.boolean(m['invoiced']),
      );

  final int id;
  final String? jobNo;
  final String? saleDate;
  final String? statusName;
  final String? customerName;
  final String? employeeName;
  final bool invoiced;

  String get status {
    final s = (statusName ?? '').trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    return s.isEmpty ? 'NO STATUS' : s;
  }

  String get customer => (customerName ?? '').trim().isEmpty ? '(no customer)' : customerName!.trim();
  String get employee => (employeeName ?? '').trim().isEmpty ? '(no employee)' : employeeName!.trim();
}

class MonthJobs {
  const MonthJobs({required this.month, required this.type, this.jobs = const [], this.cut = false});

  factory MonthJobs.fromJava(Map<String, dynamic> m) => MonthJobs(
        month: JsonRead.string(m['month']),
        type: JsonRead.integer(m['type'], fallback: 1),
        cut: JsonRead.boolean(m['cut']),
        jobs: JsonRead.listOfMaps(m['jobs']).map(MonthJob.fromJava).toList(),
      );

  final String month;
  final int type;
  final List<MonthJob> jobs;
  final bool cut;
}

typedef Count = ({String name, int count});

/// Each status with its jobs, most first (ties by name).
List<Count> monthStatusCounts(List<MonthJob> jobs) {
  final m = <String, int>{};
  for (final j in jobs) {
    m[j.status] = (m[j.status] ?? 0) + 1;
  }
  final out = [for (final e in m.entries) (name: e.key, count: e.value)]
    ..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.name.compareTo(b.name));
  return out;
}

/// One employee or customer: total, and jobs per status (most first).
class MonthGroup {
  MonthGroup(this.name);

  final String name;
  int total = 0;
  final Map<String, int> byStatus = {};

  List<Count> get statuses {
    final out = [for (final e in byStatus.entries) (name: e.key, count: e.value)]
      ..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.name.compareTo(b.name));
    return out;
  }
}

List<MonthGroup> monthGroups(List<MonthJob> jobs, String Function(MonthJob) by) {
  final m = <String, MonthGroup>{};
  for (final j in jobs) {
    final g = m.putIfAbsent(by(j), () => MonthGroup(by(j)));
    g.total += 1;
    g.byStatus[j.status] = (g.byStatus[j.status] ?? 0) + 1;
  }
  final out = m.values.toList()
    ..sort((a, b) => b.total != a.total ? b.total.compareTo(a.total) : a.name.compareTo(b.name));
  return out;
}

List<MonthJob> monthFilter(List<MonthJob> jobs, {String? status, String? employee, String? customer}) => [
      for (final j in jobs)
        if ((status == null || j.status == status) &&
            (employee == null || j.employee == employee) &&
            (customer == null || j.customer == customer))
          j,
    ];

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// One colour per kind of status, so the same status always looks the same (billing amber, assigned blue …).
Color monthStatusColor(String status) {
  final s = status.toUpperCase();
  if (s.contains('CANCEL')) return const Color(0xFFD92D20);
  if (s.contains('BILLING')) return const Color(0xFFDC6803);
  if (s.contains('COMPLET')) return const Color(0xFF079455);
  if (s.contains('POD')) return const Color(0xFFE04F16);
  if (s.contains('WAREHOUSE')) return const Color(0xFF7A5AF8);
  if (s.contains('ASSIGN')) return const Color(0xFF1570EF);
  if (s.contains('DELIVERY') || s.contains('DROP')) return const Color(0xFF0E9384);
  if (s.contains('VESSEL') || s.contains('FLIGHT') || s.contains('AIRPORT')) return const Color(0xFF444CE7);
  if (s.contains('PICK')) return const Color(0xFF0BA5EC);
  return const Color(0xFF667085);
}

/// The SO tab / CEO filter → the API type: 1 all, 2 with invoice, 3 without invoice.
int monthJobsType({required bool withInvoice, required bool withoutInvoice}) =>
    withInvoice ? 2 : (withoutInvoice ? 3 : 1);

// ═══ date range (owner 2026-11-18: from - to, easy to change) ═══

/// Both days included.
class DayRange {
  const DayRange(this.from, this.to);

  final DateTime from;
  final DateTime to;

  String get fromParam => _ymd(from);
  String get toParam => _ymd(to);
  String get key => '$fromParam|$toParam';

  int get days => DateTime(to.year, to.month, to.day).difference(DateTime(from.year, from.month, from.day)).inDays + 1;

  bool get wholeMonth => from.day == 1 && to.year == from.year && to.month == from.month && to.day == _lastDay(from).day;

  @override
  bool operator ==(Object other) => other is DayRange && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _lastDay(DateTime d) => DateTime(d.year, d.month + 1, 0);
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

enum QuickRange {
  today('Today'),
  week('This week'),
  month('This month'),
  lastMonth('Last month'),
  last30('Last 30 days');

  const QuickRange(this.label);
  final String label;
}

/// Week = Monday to today; this month = the whole month (like the "This Month" card).
DayRange quickRange(QuickRange q, [DateTime? now]) {
  final t = _day(now ?? DateTime.now());
  switch (q) {
    case QuickRange.today:
      return DayRange(t, t);
    case QuickRange.week:
      return DayRange(t.subtract(Duration(days: t.weekday - 1)), t);
    case QuickRange.lastMonth:
      final f = DateTime(t.year, t.month - 1, 1);
      return DayRange(f, _lastDay(f));
    case QuickRange.last30:
      return DayRange(t.subtract(const Duration(days: 29)), t);
    case QuickRange.month:
      final f = DateTime(t.year, t.month, 1);
      return DayRange(f, _lastDay(f));
  }
}

QuickRange? quickOf(DayRange r, [DateTime? now]) {
  for (final q in QuickRange.values) {
    if (quickRange(q, now) == r) return q;
  }
  return null;
}

/// ‹ › : a whole month moves a month; any other range by its own length.
DayRange shiftRange(DayRange r, int by) {
  if (r.wholeMonth) {
    final f = DateTime(r.from.year, r.from.month + by, 1);
    return DayRange(f, _lastDay(f));
  }
  final n = r.days * by;
  return DayRange(_day(r.from).add(Duration(days: n)), _day(r.to).add(Duration(days: n)));
}

/// "Nov 2026", "18 Nov 2026" or "3 Nov – 18 Nov 2026".
String rangeLabel(DayRange r) {
  String dm(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  if (r.wholeMonth) return '${_months[r.from.month - 1]} ${r.from.year}';
  if (r.days == 1) return '${dm(r.from)} ${r.from.year}';
  return '${dm(r.from)} – ${dm(r.to)} ${r.to.year}';
}
