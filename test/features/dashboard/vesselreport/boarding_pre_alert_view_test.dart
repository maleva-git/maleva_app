import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/model/boarding_rules.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/view/boarding_vsl_view.dart';

String at(int daysAhead, String clock) {
  final n = DateTime.now();
  final d = DateTime(n.year, n.month, n.day + daysAhead);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $clock:00';
}

void main() {
  final rows = [
    {'saleOrderMasterRefId': 1, 'jobNo': 'MY0001', 'loadingVesselName': 'MSC ANNA', 'seta': at(1, '08:00'),
      'sPort': 'WESTPORT-B18', 'customerName': 'FUJI', 'jobStatus': 'ASSIGNED'},
    {'saleOrderMasterRefId': 2, 'jobNo': 'MY0002', 'loadingVesselName': 'WAN HAI 510', 'seta': at(2, '10:00'),
      'sPort': 'NORTHPORT- B10', 'customerName': 'MTT', 'jobStatus': 'ASSIGNED'},
  ];

  Future<void> pump(WidgetTester tester, Future<List<Map<String, dynamic>>> Function(DateTime, DateTime) load,
      {VoidCallback? onPdf}) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: BoardingPreAlertView(key: UniqueKey(), onPdf: onPdf ?? () {}, load: load)));
    await tester.pumpAndSettle();
  }

  testWidgets('tomorrow: the vessels coming, read only, with the day and the counts', (tester) async {
    DateTime? asked;
    await pump(tester, (from, to) async {
      asked = from;
      return rows;
    });
    expect(tester.takeException(), isNull);
    final n = DateTime.now();
    expect(asked, DateTime(n.year, n.month, n.day + 1));
    expect(find.textContaining('TOMORROW ·'), findsOneWidget);
    expect(find.text('MSC ANNA'), findsOneWidget);
    expect(find.text('MY0001'), findsOneWidget);
    // the day after is not tomorrow's
    expect(find.text('MY0002'), findsNothing);
    expect(find.text('Vessels coming'), findsOneWidget);
    // a look ahead: no Photo or Done
    expect(find.text('Job done'), findsNothing);
    expect(find.text('Photo'), findsNothing);
  });

  testWidgets('next 3 days: day by day', (tester) async {
    await pump(tester, (from, to) async => rows);
    await tester.tap(find.text('Next 3 days'));
    await tester.pumpAndSettle();
    // two vessels: each is one button, a tap shows its jobs
    expect(find.text('MY0001'), findsNothing);
    await tester.tap(find.text('MSC ANNA'));
    await tester.tap(find.text('WAN HAI 510'));
    await tester.pump();
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.text('MY0002'), findsOneWidget);
  });

  testWidgets('a failed load says so, and an empty answer says no vessel is coming', (tester) async {
    await pump(tester, (from, to) async => throw Exception('timeout'));
    expect(find.text('Could not load the coming vessels'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pump(tester, (from, to) async => const []);
    expect(find.text('No vessel coming'), findsOneWidget);
  });

  testWidgets('PDF opens the Pre Alert form', (tester) async {
    var opened = 0;
    await pump(tester, (from, to) async => rows, onPdf: () => opened++);
    // the chips scroll sideways on a narrow phone
    await tester.ensureVisible(find.text('PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF'));
    expect(opened, 1);
  });

  test('the ranges start tomorrow', () {
    final now = DateTime(2026, 11, 19, 10);
    expect(aheadDays(AheadRange.tomorrow, now), [DateTime(2026, 11, 20)]);
    expect(aheadDays(AheadRange.next3, now).last, DateTime(2026, 11, 22));
    expect(aheadDayTitle(DateTime(2026, 11, 20), now), 'Tomorrow · Fri 20 Nov');
    expect(aheadDayTitle(DateTime(2026, 11, 21), now), 'Sat 21 Nov');
  });
}
