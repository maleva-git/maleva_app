import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/view/boarding_vsl_view.dart';

Map<String, dynamic> row(int id, String jobNo, Map<String, dynamic> more) =>
    {'saleOrderMasterRefId': id, 'jobNo': jobNo, ...more};

void main() {
  String today(String clock) {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $clock:00';
  }

  final rows = [
    row(1, 'MY0001', {'loadingVesselName': 'MTT KUCHING DUA', 'seta': today('12:00'), 'sPort': 'WESTPORT-B18',
      'customerName': 'FUJI', 'jobStatus': 'ASSIGNED', 'pkg': '3 PKG'}),
    row(2, 'MY0002', {'loadingVesselName': 'WAN HAI 510', 'seta': today('07:00'), 'sPort': 'NORTHPORT- B10',
      'customerName': 'MTT', 'jobStatus': 'ASSIGNED'}),
    row(3, 'MY0003', {'customerName': 'NO SHIP LTD', 'jobStatus': 'ASSIGNED'}),
  ];

  /// Opens every folded vessel (each vessel is one button; a tap shows its jobs).
  Future<void> openVessels(WidgetTester tester) async {
    while (find.byIcon(Icons.expand_more_rounded).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.expand_more_rounded).first);
      await tester.pump();
    }
  }

  Future<void> pump(WidgetTester tester,
      {List<Map<String, dynamic>>? data, bool? today, bool loading = false, bool refreshing = false, String? error,
      String? ports}) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: BoardingVslView(
        rows: data ?? rows, loading: loading, refreshing: refreshing, error: error,
        errorAt: error == null ? null : DateTime(2026, 11, 19, 10, 42), ports: ports, isPlanToday: today ?? true,
        onDay: (_) {}, onReload: () {}, onEdit: (_) {},
      ),
    ));
    await tester.pump();
  }

  testWidgets('lists every job under its vessel in time order, with counts and port chips', (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    await openVessels(tester);
    final wan = tester.getTopLeft(find.text('WAN HAI 510')).dy;
    final kuching = tester.getTopLeft(find.text('MTT KUCHING DUA')).dy;
    final noDate = tester.getTopLeft(find.text('NO DATE ON THE JOB: CHECK WITH THE OFFICE')).dy;
    expect(wan < kuching && kuching < noDate, isTrue);
    for (final job in ['MY0001', 'MY0002', 'MY0003']) {
      expect(find.text(job), findsOneWidget);
    }
    expect(find.text('To do'), findsOneWidget);
    expect(find.text('My ports  3'), findsOneWidget);
    expect(find.text('WESTPORT-B18  1'), findsOneWidget);
    // the job with no vessel and no date is kept at the end, under its own title
    expect(find.text('NO DATE ON THE JOB: CHECK WITH THE OFFICE'), findsOneWidget);
    // step 1 first (owner 2026-11-19): the button starts the work; the steps box names both steps
    expect(find.text('1 · Loading under progress'), findsNWidgets(3));
    expect(find.text('Loading steps'), findsNWidgets(3));
    expect(find.text('Photo'), findsNWidgets(3));
  });

  testWidgets('a port chip shows only that port; an empty page says why', (tester) async {
    await pump(tester);
    // the port chips scroll sideways on a narrow phone
    await tester.ensureVisible(find.text('WESTPORT-B18  1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WESTPORT-B18  1'));
    await tester.pump();
    await openVessels(tester);
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.text('MY0002'), findsNothing);

    await pump(tester, data: const []);
    expect(find.text('No open job at your ports'), findsOneWidget);
  });

  testWidgets('a failed load says so, never "no jobs"', (tester) async {
    await pump(tester, data: const [], error: 'Connection timed out');
    expect(find.text('Could not load your jobs'), findsOneWidget);
    expect(find.text('No open job at your ports'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the last list and says it may be out of date', (tester) async {
    await pump(tester, error: 'Connection timed out');
    await openVessels(tester);
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.textContaining('Could not refresh at 10:42'), findsOneWidget);
    expect(find.textContaining('may be out of date'), findsOneWidget);
  });

  testWidgets('a refresh keeps the list where it is, with no skeleton', (tester) async {
    await pump(tester, refreshing: true);
    await openVessels(tester);
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('Refreshing'), findsOneWidget);
  });

  testWidgets('only the day\'s work: an older job and a done job are not shown', (tester) async {
    final old = row(9, 'MY0009', {'loadingVesselName': 'OLD SHIP', 'seta': '2026-01-10 08:00:00', 'jobStatus': 'ASSIGNED'});
    final done = row(8, 'MY0008', {'loadingVesselName': 'WAN HAI 510', 'seta': today('07:00'), 'jobStatus': 'DELIVERY DONE'});
    await pump(tester, data: [...rows, old, done]);
    await openVessels(tester);
    expect(find.text('MY0009'), findsNothing);
    expect(find.text('MY0008'), findsNothing);
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.text('OLD SHIP'), findsNothing);
  });

  testWidgets('when all the day\'s work is done it says so', (tester) async {
    final done = row(8, 'MY0008', {'loadingVesselName': 'WAN HAI 510', 'seta': today('07:00'), 'jobStatus': 'DELIVERY DONE'});
    await pump(tester, data: [done]);
    expect(find.text('All done for today'), findsOneWidget);
  });

  testWidgets('Step 1 does nothing silently when the status list is not loaded: it says so and the job stays',
      (tester) async {
    await pump(tester);
    await openVessels(tester);
    await tester.tap(find.text('1 · Loading under progress').first);
    await tester.pump();
    expect(find.textContaining('status list is not loaded'), findsOneWidget);
    expect(find.text('MY0002'), findsOneWidget);
  });

  testWidgets('the loading and empty states lay out inside the list (no unbounded height)', (tester) async {
    await pump(tester, data: const [], loading: true);
    expect(tester.takeException(), isNull);
    await pump(tester, data: const []);
    expect(tester.takeException(), isNull);
    await pump(tester, data: const [], error: 'timeout');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an offland job sent as an OFF row shows as Offload at its vessel, once', (tester) async {
    await pump(tester, data: [
      row(5, 'MY0005', {'vesselLeg': 'OFF', 'loadingVesselName': 'HANOVER EXPRESS', 'offVesselName': '',
        'soeta': today('13:15'), 'oPort': 'PTP-J33', 'jobStatus': 'ASSIGNED'}),
    ]);
    expect(find.text('HANOVER EXPRESS'), findsOneWidget);
    expect(find.text('MY0005'), findsOneWidget);
    expect(find.text('Offload'), findsOneWidget);
    expect(find.text('1 · Offload under process'), findsOneWidget);
    expect(find.text('Offload steps'), findsOneWidget);
  });

  testWidgets('an empty list says why: no ports, no job at the ports, or work on other days', (tester) async {
    await pump(tester, data: const [], ports: '');
    expect(find.text('No ports set for you'), findsWidgets);

    await pump(tester, data: const [], ports: 'WESTPORT-B18,NORTHPORT- B10');
    expect(find.text('Your ports: WESTPORT-B18, NORTHPORT- B10'), findsOneWidget);
    expect(find.text('No open job at your ports'), findsOneWidget);

    final later = row(7, 'MY0007', {'loadingVesselName': 'NEXT WEEK', 'seta': '2099-01-01 08:00:00', 'jobStatus': 'ASSIGNED'});
    await pump(tester, data: [later], ports: 'WESTPORT-B18');
    expect(find.text('No work for today'), findsOneWidget);
    expect(find.textContaining('1 open job is at your ports on other days (Thu 1 Jan)'), findsOneWidget);
    expect(find.textContaining('Jobs already done'), findsOneWidget);
    expect(find.text('See tomorrow'), findsOneWidget);
  });

  testWidgets('each vessel is one button: folded with its job count, a tap shows its jobs and hides them again',
      (tester) async {
    await pump(tester);
    expect(find.text('MY0001'), findsNothing);
    expect(find.text('1 job'), findsNWidgets(2));
    await tester.tap(find.text('MTT KUCHING DUA'));
    await tester.pump();
    expect(find.text('MY0001'), findsOneWidget);
    expect(find.text('MY0002'), findsNothing);
    await tester.tap(find.text('MTT KUCHING DUA'));
    await tester.pump();
    expect(find.text('MY0001'), findsNothing);
  });

  testWidgets('a search opens the vessels with matching jobs', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'northport');
    await tester.pump();
    expect(find.text('MY0002'), findsOneWidget);
    expect(find.text('MY0001'), findsNothing);
  });
}
