import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/month_jobs/month_jobs_api.dart';
import 'package:maleva/features/dashboard/month_jobs/month_jobs_card.dart';
import 'package:maleva/features/dashboard/month_jobs/month_jobs_models.dart';

class RouteAdapter implements HttpClientAdapter {
  final Map<String, (int, String)> replies = {};
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancelFuture) async {
    requests.add(options);
    final (status, body) = replies['${options.method} ${options.path}'] ?? (404, '{}');
    return ResponseBody.fromString(body, status, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

String ok(Object? data) => jsonEncode({'IsSuccess': true, 'StatusCode': 200, 'Data1': data});

Map<String, dynamic> job(int id, String status, String employee, String customer) => {
      'id': id,
      'jobNo': 'MY$id',
      'saleDate': '2026-11-16',
      'statusName': status,
      'customerName': customer,
      'employeeName': employee,
      'invoiced': false,
    };

/// mjs1 in the app: the month's jobs by status, employee and customer.
void main() {
  final rows = [
    job(1, 'ASSIGNED', 'SHALINI', 'FUJI'),
    job(2, 'ASSIGNED', 'SHALINI', 'CIVA'),
    job(3, 'WAITING FOR BILLING', 'ANNA', 'FUJI'),
    job(4, ' waiting for billing ', 'SHALINI', 'FUJI'),
    job(5, 'AT WAREHOUSE', 'ANNA', 'CIVA'),
  ];

  group('groupings', () {
    final jobs = rows.map(MonthJob.fromJava).toList();

    test('status counts ignore case and spaces, most first', () {
      expect(monthStatusCounts(jobs).map((c) => '${c.name} ${c.count}'),
          ['ASSIGNED 2', 'WAITING FOR BILLING 2', 'AT WAREHOUSE 1']);
    });

    test('groups by employee with their statuses; filters combine', () {
      final g = monthGroups(jobs, (j) => j.employee);
      expect(g.map((x) => '${x.name} ${x.total}'), ['SHALINI 3', 'ANNA 2']);
      expect(g.first.statuses.first.name, 'ASSIGNED');
      expect(monthFilter(jobs, status: 'WAITING FOR BILLING', customer: 'FUJI').map((j) => j.id), [3, 4]);
    });

    test('the filter type and colours', () {
      expect(monthJobsType(withInvoice: false, withoutInvoice: false), 1);
      expect(monthJobsType(withInvoice: true, withoutInvoice: false), 2);
      expect(monthJobsType(withInvoice: false, withoutInvoice: true), 3);
      expect(monthStatusColor('WAITING FOR BILLING'), isNot(monthStatusColor('ASSIGNED')));
    });
  });

  group('date range', () {
    final now = DateTime(2026, 11, 18); // Wednesday

    test('quick ranges', () {
      expect(quickRange(QuickRange.today, now).key, '2026-11-18|2026-11-18');
      expect(quickRange(QuickRange.week, now).key, '2026-11-16|2026-11-18');
      expect(quickRange(QuickRange.month, now).key, '2026-11-01|2026-11-30');
      expect(quickRange(QuickRange.lastMonth, now).key, '2026-10-01|2026-10-31');
      expect(quickRange(QuickRange.last30, now).key, '2026-10-20|2026-11-18');
      expect(quickOf(DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)), now), QuickRange.month);
      expect(quickOf(DayRange(DateTime(2026, 11, 2), DateTime(2026, 11, 30)), now), isNull);
    });

    test('‹ › moves a month by a month, other ranges by their length; labels', () {
      expect(shiftRange(DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)), -1).key, '2026-10-01|2026-10-31');
      expect(shiftRange(DayRange(DateTime(2026, 1, 1), DateTime(2026, 1, 31)), -1).key, '2025-12-01|2025-12-31');
      expect(shiftRange(DayRange(DateTime(2026, 11, 16), DateTime(2026, 11, 18)), -1).key, '2026-11-13|2026-11-15');
      expect(rangeLabel(DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30))), 'Nov 2026');
      expect(rangeLabel(DayRange(DateTime(2026, 11, 18), DateTime(2026, 11, 18))), '18 Nov 2026');
      expect(rangeLabel(DayRange(DateTime(2026, 11, 3), DateTime(2026, 11, 18))), '3 Nov – 18 Nov 2026');
    });
  });

  testWidgets('a quick range asks the server for its from - to', (tester) async {
    final adapter = RouteAdapter()
      ..replies['GET /api/dashboard/month-jobs/6'] = (200, ok({'type': 1, 'cut': false, 'jobs': rows}));
    final api = MonthJobsApi(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter, companyId: () => 6);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MonthJobsCard(type: 1, api: api)))));
    await tester.pumpAndSettle();
    final month = quickRange(QuickRange.month);
    expect(adapter.requests.last.queryParameters['from'], month.fromParam);
    expect(adapter.requests.last.queryParameters['to'], month.toParam);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    final today = quickRange(QuickRange.today);
    expect(adapter.requests.last.queryParameters['from'], today.fromParam);
    expect(adapter.requests.last.queryParameters['to'], today.fromParam);
    expect(find.text('Pick dates'), findsOneWidget);

    // back to this month: kept, no new request
    final before = adapter.requests.length;
    await tester.tap(find.text('This month'));
    await tester.pumpAndSettle();
    expect(adapter.requests.length, before);
  });

  testWidgets('the card: one request, chips filter, switch views, a person opens their jobs', (tester) async {
    final adapter = RouteAdapter()
      ..replies['GET /api/dashboard/month-jobs/6'] = (200, ok({'month': '2026-11', 'type': 2, 'cut': false, 'jobs': rows}));
    final api = MonthJobsApi(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter, companyId: () => 6);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: MonthJobsCard(type: 2, api: api, filterLabel: 'With invoice'))),
    ));
    await tester.pumpAndSettle();

    expect(adapter.requests.single.queryParameters['type'], 2);
    expect(find.text('5 jobs · With invoice'), findsOneWidget);
    expect(find.text('ASSIGNED'), findsOneWidget);
    expect(find.text('SHALINI'), findsOneWidget);

    // tap a status: only its jobs count
    await tester.tap(find.text('WAITING FOR BILLING'));
    await tester.pumpAndSettle();
    expect(find.text('ANNA'), findsOneWidget);

    // Jobs view lists the filtered jobs, no new request
    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('MY3'), findsOneWidget);
    expect(find.text('MY4'), findsOneWidget);
    expect(find.text('MY1'), findsNothing);
    expect(adapter.requests, hasLength(1));

    // a person opens their jobs in a sheet
    await tester.tap(find.text('Employees'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ANNA'));
    await tester.pumpAndSettle();
    expect(find.text('ANNA · WAITING FOR BILLING'), findsOneWidget);
    expect(find.text('1 jobs'), findsOneWidget);
  });

  testWidgets('a refusal shows the server message and Try again', (tester) async {
    final adapter = RouteAdapter()
      ..replies['GET /api/dashboard/month-jobs/6'] = (403, jsonEncode({'message': 'Only the CEO and Super Admin can see sale order numbers'}));
    final api = MonthJobsApi(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter, companyId: () => 6);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MonthJobsCard(type: 1, api: api))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only the CEO and Super Admin'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
