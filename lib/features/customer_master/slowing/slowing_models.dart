import 'package:maleva/core/utils/json_read.dart';

/// Customer slowing warning v1 (change `customer-slowing-warning`): the Java `CustomerSlowingService.Page` read as
/// it is. A regular customer is listed when its last 3 months are 60% of its normal or lower.
enum SlowingLevel { high, medium, low }

SlowingLevel slowingLevelOf(String? text) => switch ((text ?? '').toUpperCase()) {
      'HIGH' => SlowingLevel.high,
      'MEDIUM' => SlowingLevel.medium,
      _ => SlowingLevel.low,
    };

class SlowingCustomer {
  const SlowingCustomer({
    required this.customerId,
    required this.customerIds,
    required this.name,
    required this.level,
    required this.normalPerMonth,
    required this.last3MonthsPerMonth,
    required this.missingPerMonth,
    required this.jobsLast28Days,
    required this.daysSinceLastJob,
    this.lastJobDate,
    this.jobTypeDropped,
    this.handledByName,
  });

  factory SlowingCustomer.fromJava(Map<String, dynamic> m) => SlowingCustomer(
        customerId: JsonRead.integer(m['customerId']),
        customerIds: [for (final v in (m['customerIds'] is List ? m['customerIds'] as List : const [])) JsonRead.integer(v)],
        name: JsonRead.string(m['name']).trim(),
        level: slowingLevelOf(JsonRead.stringOrNull(m['level'])),
        normalPerMonth: JsonRead.number(m['normalPerMonth']),
        last3MonthsPerMonth: JsonRead.number(m['last3MonthsPerMonth']),
        missingPerMonth: JsonRead.number(m['missingPerMonth']),
        jobsLast28Days: JsonRead.integer(m['jobsLast28Days']),
        daysSinceLastJob: JsonRead.integer(m['daysSinceLastJob']),
        lastJobDate: JsonRead.date(m['lastJobDate']),
        jobTypeDropped: JsonRead.stringOrNull(m['jobTypeDropped'])?.trim(),
        handledByName: JsonRead.stringOrNull(m['handledByName'])?.trim(),
      );

  final int customerId;
  final List<int> customerIds;
  final String name;
  final SlowingLevel level;
  final double normalPerMonth;
  final double last3MonthsPerMonth;
  final double missingPerMonth;
  final int jobsLast28Days;
  final int daysSinceLastJob;
  final DateTime? lastJobDate;
  final String? jobTypeDropped;
  final String? handledByName;
}

class SlowingPage {
  const SlowingPage({this.asOf, this.scored = 0, this.missingPerMonth = 0, this.rows = const []});

  factory SlowingPage.fromJava(Map<String, dynamic> m) => SlowingPage(
        asOf: JsonRead.date(m['asOf']),
        scored: JsonRead.integer(m['scored']),
        missingPerMonth: JsonRead.number(m['missingPerMonth']),
        rows: [for (final r in JsonRead.listOfMaps(m['rows'])) SlowingCustomer.fromJava(r)],
      );

  final DateTime? asOf;
  final int scored;
  final double missingPerMonth;
  final List<SlowingCustomer> rows;
}

String one(double v) => ((v * 10).round() / 10).toStringAsFixed(1);

String dayText(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// "14 customers booking less · 28.4 jobs a month missing".
String slowingSummary(SlowingPage p) => p.rows.isEmpty
    ? 'No regular customer is booking less than normal (${p.scored} checked)'
    : '${p.rows.length} customer${p.rows.length == 1 ? '' : 's'} booking less · ${one(p.missingPerMonth)} jobs a month missing';

/// "Normal 9.4 → 0.0 a month".
String paceText(SlowingCustomer c) => 'Normal ${one(c.normalPerMonth)} → ${one(c.last3MonthsPerMonth)} a month';

String levelLabel(SlowingLevel l) => switch (l) {
      SlowingLevel.high => 'HIGH',
      SlowingLevel.medium => 'MEDIUM',
      SlowingLevel.low => 'LOW',
    };

List<SlowingCustomer> rowsAt(List<SlowingCustomer> rows, SlowingLevel? level) =>
    level == null ? rows : rows.where((r) => r.level == level).toList();
