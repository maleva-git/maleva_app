import 'dart:math' as math;

import 'package:maleva/core/utils/json_read.dart';

/// TR job target (change `tr-job-target`): the Java `TrJobTargetService.Summary` read as it is. TR jobs on the plans
/// against the day, week, month and year targets; the wording is the web page's.
enum TrWhen { past, today, coming }

TrWhen trWhenOf(String? text) => switch ((text ?? '').toUpperCase()) {
      'TODAY' => TrWhen.today,
      'COMING' => TrWhen.coming,
      _ => TrWhen.past,
    };

DateTime _day(dynamic v) {
  final d = JsonRead.date(v) ?? DateTime(2000);
  return DateTime(d.year, d.month, d.day);
}

class TrDay {
  const TrDay({required this.date, required this.target, required this.jobs, required this.when, this.booked = 0});

  factory TrDay.fromJava(Map<String, dynamic> m) => TrDay(
        date: _day(m['date']),
        target: JsonRead.integer(m['target']),
        jobs: JsonRead.integer(m['jobs']),
        when: trWhenOf(JsonRead.stringOrNull(m['when'])),
        booked: JsonRead.integer(m['booked']),
      );

  final DateTime date;
  final int target;
  final int jobs;
  final TrWhen when;

  /// TR jobs in Sale Order with this pickup date that are on no plan yet.
  final int booked;
}

class TrPeriod {
  const TrPeriod({
    required this.from,
    required this.to,
    this.target = 0,
    this.done = 0,
    this.stillNeeded = 0,
    this.daysLeft = 0,
    this.neededPerDay = 0,
    this.planned = 0,
    this.booked = 0,
  });

  factory TrPeriod.fromJava(Map<String, dynamic> m) => TrPeriod(
        from: _day(m['from']),
        to: _day(m['to']),
        target: JsonRead.integer(m['target']),
        done: JsonRead.integer(m['done']),
        stillNeeded: JsonRead.integer(m['stillNeeded']),
        daysLeft: JsonRead.integer(m['daysLeft']),
        neededPerDay: JsonRead.integer(m['neededPerDay']),
        planned: JsonRead.integer(m['planned']),
        booked: JsonRead.integer(m['booked']),
      );

  final DateTime from;
  final DateTime to;
  final int target;
  final int done;
  final int stillNeeded;
  final int daysLeft;
  final int neededPerDay;
  final int planned;

  /// Jobs in Sale Order for the days after today that are on no plan yet.
  final int booked;
}

class TrWeek {
  const TrWeek({required this.from, required this.to, required this.target, required this.jobs});

  factory TrWeek.fromJava(Map<String, dynamic> m) => TrWeek(
        from: _day(m['from']),
        to: _day(m['to']),
        target: JsonRead.integer(m['target']),
        jobs: JsonRead.integer(m['jobs']),
      );

  final DateTime from;
  final DateTime to;
  final int target;
  final int jobs;
}

class TrSummary {
  const TrSummary({
    required this.today,
    required this.from,
    required this.to,
    required this.perDay,
    required this.targetSaved,
    required this.days,
    required this.rangeTarget,
    required this.rangeJobs,
    required this.week,
    required this.month,
    required this.year,
    required this.lastWeeks,
  });

  factory TrSummary.fromJava(Map<String, dynamic> m) => TrSummary(
        today: _day(m['today']),
        from: _day(m['from']),
        to: _day(m['to']),
        perDay: JsonRead.integer(JsonRead.map(m['target'])['perDay']),
        targetSaved: JsonRead.boolean(m['targetSaved']),
        days: [for (final d in JsonRead.listOfMaps(m['days'])) TrDay.fromJava(d)],
        rangeTarget: JsonRead.integer(m['rangeTarget']),
        rangeJobs: JsonRead.integer(m['rangeJobs']),
        week: TrPeriod.fromJava(JsonRead.map(m['week'])),
        month: TrPeriod.fromJava(JsonRead.map(m['month'])),
        year: TrPeriod.fromJava(JsonRead.map(m['year'])),
        lastWeeks: [for (final w in JsonRead.listOfMaps(m['lastWeeks'])) TrWeek.fromJava(w)],
      );

  final DateTime today;
  final DateTime from;
  final DateTime to;
  final int perDay;
  final bool targetSaved;
  final List<TrDay> days;
  final int rangeTarget;
  final int rangeJobs;
  final TrPeriod week;
  final TrPeriod month;
  final TrPeriod year;
  final List<TrWeek> lastWeeks;

  /// Today's jobs: from the asked days when today is among them, else the week card cannot say, so 0.
  TrDay? get todayRow {
    for (final d in days) {
      if (d.when == TrWhen.today) return d;
    }
    return null;
  }
}

class TrJob {
  const TrJob({
    required this.jobNo,
    required this.customer,
    this.pickup,
    this.delivery,
    this.origin = '',
    this.destination = '',
    this.truck = '',
    this.planNo = '',
    this.shipment = 0,
  });

  factory TrJob.fromJava(Map<String, dynamic> m) => TrJob(
        jobNo: JsonRead.string(m['jobNo']).trim(),
        customer: JsonRead.string(m['customer']).trim(),
        pickup: JsonRead.date(m['pickup']),
        delivery: JsonRead.date(m['delivery']),
        origin: JsonRead.string(m['origin']).trim(),
        destination: JsonRead.string(m['destination']).trim(),
        truck: JsonRead.string(m['truck']).trim(),
        planNo: JsonRead.string(m['planNo']).trim(),
        shipment: JsonRead.integer(m['shipment']),
      );

  final String jobNo;
  final String customer;
  final DateTime? pickup;
  final DateTime? delivery;
  final String origin;
  final String destination;
  final String truck;
  final String planNo;

  /// Which shipment (truck load) of the job: 1, 2 …; 0 for a job that is on no plan yet.
  final int shipment;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "2026-11-12", as the API asks.
String isoDay(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Thu 12 Nov".
String dayLabel(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// "9 Nov – 15 Nov 2026".
String rangeLabel(DateTime from, DateTime to) =>
    '${from.day} ${_months[from.month - 1]} – ${to.day} ${_months[to.month - 1]} ${to.year}';

/// "12/11 11:00", or "—".
String timeLabel(DateTime? t) => t == null ? '—' : '${_two(t.day)}/${_two(t.month)} ${_two(t.hour)}:${_two(t.minute)}';

/// Monday of [d]'s week (week = Monday to Sunday).
DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// What a day has to reach: its target, or more on a coming day of this month when the month is behind.
int dayGoal(TrDay day, TrPeriod month) =>
    day.when == TrWhen.coming && !day.date.isAfter(month.to) ? math.max(day.target, month.neededPerDay) : day.target;

enum TrTone { good, short, find }

({String text, TrTone tone}) dayResult(TrDay day, TrPeriod month) {
  if (day.when == TrWhen.coming) {
    // jobs already in Sale Order for the day need no searching, only planning (owner 2026-11-12)
    final goal = dayGoal(day, month);
    final missing = goal - day.jobs - day.booked;
    if (missing > 0) return (text: '$missing more to find', tone: TrTone.find);
    return (text: day.jobs >= goal ? 'Enough planned' : 'Enough in sale order', tone: TrTone.good);
  }
  final diff = day.jobs - day.target;
  if (diff < 0) return (text: '${-diff} short', tone: TrTone.short);
  return (text: diff == 0 ? 'On target' : '$diff over', tone: TrTone.good);
}

/// The line under a period's number: what is still needed and how many a day.
String catchUpText(TrPeriod p) {
  if (p.stillNeeded == 0) return 'Target reached';
  if (p.daysLeft == 0) return '${p.stillNeeded} short';
  return '${p.stillNeeded} still needed · ${p.neededPerDay} a day for ${p.daysLeft} day${p.daysLeft == 1 ? '' : 's'}';
}

/// How far the plans of the coming days already cover what is still needed.
String plannedText(TrPeriod p) {
  if (p.daysLeft == 0 || p.stillNeeded == 0) return '';
  final gap = p.stillNeeded - p.planned - p.booked;
  final have = p.booked > 0 ? '${p.planned} already planned · ${p.booked} in sale order' : '${p.planned} already planned';
  return gap > 0 ? '$have · $gap more to find' : '$have · enough';
}

/// 0.0 to 1.0 for a progress bar.
double share(int done, int target) => target > 0 ? math.min(1, done / target).toDouble() : 0;
