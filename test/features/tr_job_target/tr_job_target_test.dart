import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/tr_job_target/tr_job_target_api.dart';
import 'package:maleva/features/tr_job_target/tr_job_target_models.dart';
import 'package:maleva/features/tr_job_target/tr_job_target_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_fonts.dart';

/// The Java `GET /api/tr-job-targets` Data1, as it is sent: Thursday 12 Nov 2026, the week 9 - 15 Nov.
Map<String, dynamic> javaSummary({String from = '2026-11-09'}) => {
      'today': '2026-11-12',
      'from': from,
      'to': '2026-11-15',
      'target': {'from': '2000-01-01', 'perDay': 10, 'perWeek': 70, 'perMonth': 300, 'perYear': 3600},
      'targetSaved': false,
      'canEdit': true,
      'days': [
        {'date': '2026-11-09', 'target': 10, 'jobs': 8, 'when': 'PAST'},
        {'date': '2026-11-10', 'target': 10, 'jobs': 13, 'when': 'PAST'},
        {'date': '2026-11-11', 'target': 10, 'jobs': 0, 'when': 'PAST'},
        {'date': '2026-11-12', 'target': 10, 'jobs': 9, 'when': 'TODAY'},
        {'date': '2026-11-13', 'target': 10, 'jobs': 11, 'when': 'COMING'},
        {'date': '2026-11-14', 'target': 10, 'jobs': 6, 'when': 'COMING', 'booked': 5},
        {'date': '2026-11-15', 'target': 10, 'jobs': 3, 'when': 'COMING'},
      ],
      'rangeTarget': 70,
      'rangeJobs': 50,
      'week': {'from': '2026-11-09', 'to': '2026-11-15', 'target': 70, 'done': 30, 'stillNeeded': 40, 'daysLeft': 3, 'neededPerDay': 14, 'planned': 20},
      'month': {'from': '2026-11-01', 'to': '2026-11-30', 'target': 300, 'done': 67, 'stillNeeded': 233, 'daysLeft': 18, 'neededPerDay': 13, 'planned': 20},
      'year': {'from': '2026-01-01', 'to': '2026-12-31', 'target': 3600, 'done': 3600, 'stillNeeded': 0, 'daysLeft': 49, 'neededPerDay': 0, 'planned': 20},
      'lastWeeks': [
        {'from': '2026-11-02', 'to': '2026-11-08', 'target': 70, 'jobs': 74},
        {'from': '2026-11-09', 'to': '2026-11-15', 'target': 70, 'jobs': 30},
      ],
    };

class _FakeApi extends TrJobTargetApi {
  _FakeApi() : super(Dio(), companyId: () => 6);

  final asked = <String>[];

  @override
  Future<Map<String, dynamic>> summary(DateTime from, DateTime to) async {
    asked.add('${isoDay(from)}..${isoDay(to)}');
    return javaSummary(from: isoDay(from));
  }

  @override
  Future<List<Map<String, dynamic>>> jobs(DateTime day) async => [
        {
          'jobId': 1, 'jobNo': 'TR002601828', 'customer': 'CEVA LOGISTICS ', 'pickup': '2026-11-12T11:00:00',
          'delivery': '2026-11-13T11:00:00', 'origin': 'PKFZ', 'destination': 'SINGAPORE', 'truck': '', 'planNo': 'PL000000833',
        },
      ];
}

void main() {
  setUpAll(installLocalTestFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'CEO'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
  });

  test('reads the Java summary as it is and words it as the web page', () {
    final s = TrSummary.fromJava(javaSummary());
    expect(s.perDay, 10);
    expect(s.days, hasLength(7));
    expect(s.todayRow!.jobs, 9);
    expect(catchUpText(s.week), '40 still needed · 14 a day for 3 days');
    expect(plannedText(s.week), '20 already planned · 20 more to find');
    expect(catchUpText(s.year), 'Target reached');
    expect(plannedText(s.year), '');
    // a coming day of a month that is behind has to reach the month's catch-up number
    expect(dayGoal(s.days[5], s.month), 13);
    // Saturday: must reach 13, 6 planned and 5 in Sale Order not planned yet, so 2 new jobs to find
    expect(s.days[5].booked, 5);
    expect(dayResult(s.days[5], s.month).text, '2 more to find');
    expect(plannedText(TrPeriod(from: DateTime(2026), to: DateTime(2026), stillNeeded: 40, daysLeft: 3, planned: 20, booked: 5)),
        '20 already planned · 5 in sale order · 15 more to find');
    expect(dayResult(s.days[0], s.month).text, '2 short');
    expect(dayResult(s.days[1], s.month).text, '3 over');
    expect(rangeLabel(s.from, s.to), '9 Nov – 15 Nov 2026');
    expect(dayLabel(s.today), 'Thu 12 Nov');
  });

  test('a week is Monday to Sunday', () {
    expect(weekStart(DateTime(2026, 11, 12)), DateTime(2026, 11, 9));
    expect(weekStart(DateTime(2026, 11, 15)), DateTime(2026, 11, 9));
    expect(weekStart(DateTime(2026, 11, 9)), DateTime(2026, 11, 9));
    expect(isoDay(addDays(DateTime(2026, 11, 30), 1)), '2026-12-01');
  });

  testWidgets('shows the week, opens the week before and the jobs of a day', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: TrJobTargetPage(api: api, today: DateTime(2026, 11, 12))));
    await tester.pumpAndSettle();
    expect(api.asked, ['2026-11-09..2026-11-15']);
    expect(find.text('9 Nov – 15 Nov 2026'), findsWidgets);
    expect(find.text('40 still needed · 14 a day for 3 days'), findsOneWidget);
    expect(find.text('Thu 12 Nov · today'), findsOneWidget);
    expect(find.text('Target 10 · pick 13'), findsNWidgets(3));
    expect(find.text('5 in sale order, not planned'), findsOneWidget);
    expect(find.byKey(const Key('tr_this_week')), findsNothing);

    await tester.tap(find.byKey(const Key('tr_day_2026-11-12')));
    await tester.pumpAndSettle();
    expect(find.text('TR002601828'), findsOneWidget);
    expect(find.text('No truck yet'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tr_week_before')));
    await tester.pumpAndSettle();
    expect(api.asked.last, '2026-11-02..2026-11-08');
    expect(find.byKey(const Key('tr_this_week')), findsOneWidget);
  });

  testWidgets('inside a dashboard tab it shows the body without its own app bar', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: TrJobTargetPage(api: _FakeApi(), today: DateTime(2026, 11, 12), embedded: true))));
    await tester.pumpAndSettle();
    expect(find.text('TR Job Target'), findsNothing);
    expect(find.text('40 still needed · 14 a day for 3 days'), findsOneWidget);
  });
}
