import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_models.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/clearance_rules.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/vesselplanningweb_model.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/view/clearance/clearance_job_sheet.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/view/clearance/clearance_widgets.dart';

VesselPlanningWebModel job(Map<String, dynamic> more) =>
    VesselPlanningWebModel.fromJson({'JobNo': 'MY002606739', 'SaleOrderMasterRefId': 7, 'SortBy': 1, ...more});

/// A narrow phone (360 wide), so anything that does not fit shows up as an overflow error.
Future<void> pumpOnPhone(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: Scaffold(body: child)));
}

void main() {
  final today = DateTime(2026, 11, 19);
  final v2v = job({
    'CustomerName': 'CEVA FREIGHT HOLDINGS (MALAYSIA) SDN BHD',
    'JobName': 'OFF LAND TRANSPORT',
    'JobStatus': 'WAITING FOR L-VESSEL',
    'PICName': 'LEKHA M',
    'OPort': 'PTP-J33',
    'SPort': 'WESTPORT-B18',
    'Offvesselname': 'HANOVER EXPRESS',
    'SOETA': '2026-11-19 13:15:00',
    'SOETB': '2026-11-19 18:00:00',
    'Loadingvesselname': 'CMA CGM ANTOINE DE SAINT EXUPERY',
    'Vessel': 'CONTAINER VESSEL',
    'SETA': '2026-11-21 15:30:00',
    'pkg': '30 cartons',
    'Remarks': 'Forklift needed at wharf',
  });

  testWidgets('a job row shows the job, its work at this vessel and its other vessel, and ticks and opens',
      (tester) async {
    var ticked = false, opened = false;
    final line = groupByVessel([v2v]).first.lines.single;
    await pumpOnPhone(
        tester,
        ClearanceJobRow(
            job: v2v, side: line.side, other: line.other, onTap: () => opened = true, onTick: (v) => ticked = v));

    expect(find.text('MY002606739'), findsOneWidget);
    expect(find.text('Offload'), findsOneWidget);
    expect(find.textContaining('Then onboard CMA CGM ANTOINE'), findsOneWidget);
    expect(find.text('WAITING FOR L-VESSEL'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(Checkbox));
    expect(ticked, isTrue);
    await tester.tap(find.text('MY002606739'));
    expect(opened, isTrue);
  });

  testWidgets('a changed job says ETA changed in place of its status', (tester) async {
    await pumpOnPhone(
        tester, ClearanceJobRow(job: v2v, side: ClearanceSide.off, changed: true, onTap: () {}, onTick: (_) {}));
    expect(find.text('ETA changed'), findsOneWidget);
    expect(find.text('WAITING FOR L-VESSEL'), findsNothing);
    // a plain job says its port and person in charge on the third line
    expect(find.text('WESTPORT-B18 · LEKHA M'), findsOneWidget);
  });

  testWidgets('a vessel heading leads with its time, and says the port time and what it was when changed',
      (tester) async {
    final group = groupByVessel([v2v]).first;
    const check = EtaCheck(saleOrderId: 7, leg: 'OFF', vesselName: 'HANOVER EXPRESS',
        currentEta: '2026-11-19T13:15', portEta: '2026-11-19T15:30', etaDiffers: true, portLabel: 'PTP');
    await pumpOnPhone(
        tester,
        Column(children: [
          ClearanceVesselHeader(group: group, today: today),
          ClearanceVesselHeader(group: group, today: today, change: changeText(check, today), isNext: true),
        ]));

    expect(find.text('HANOVER EXPRESS'), findsNWidgets(2));
    expect(find.text('13:15'), findsOneWidget);
    expect(find.text('ETB 18:00'), findsOneWidget);
    expect(find.text('15:30'), findsOneWidget);
    expect(find.text('was 13:15 · 2h 15m later'), findsOneWidget);
    expect(find.text('1 job'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ETA changed tile filters when tapped, and does nothing when there is none', (tester) async {
    var toggles = 0;
    await pumpOnPhone(
        tester,
        ClearanceTiles(jobs: 20, vessels: 18, changed: 7, changedOnly: false, onToggleChanged: () => toggles++));
    expect(find.text('20'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    await tester.tap(find.text('ETA changed'));
    expect(toggles, 1);

    await pumpOnPhone(
        tester, ClearanceTiles(jobs: 3, vessels: 2, changed: 0, changedOnly: false, onToggleChanged: () => toggles++));
    await tester.tap(find.text('ETA changed'));
    expect(toggles, 1);
  });

  testWidgets('port chips show their counts and pick a port; day chips search a day', (tester) async {
    String? port = 'unset';
    QuickDay? day;
    final ports = portCounts([v2v]);
    await pumpOnPhone(
        tester,
        Column(children: [
          ClearanceDayChips(active: QuickDay.today, onPick: (d) => day = d),
          ClearanceChipRow(
              filterOpen: false, onFilter: () {}, ports: ports, portKey: null, onPort: (k) => port = k,
              byVessel: true, onByVessel: (_) {}),
        ]));
    await tester.tap(find.text('Tomorrow'));
    expect(day, QuickDay.tomorrow);
    // the port chips scroll sideways on a narrow phone
    await tester.ensureVisible(find.text('PTP-J33  1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PTP-J33  1'));
    expect(port, 'PTP-J33');
    expect(find.text('All ports'), findsOneWidget);
  });

  testWidgets('the save bar counts the ticks and saves only when something is ticked', (tester) async {
    var saved = 0;
    await pumpOnPhone(tester, ClearanceSaveBar(ticked: 0, total: 20, busy: false, onSave: () => saved++));
    expect(find.text('0 ticked'), findsOneWidget);
    await tester.tap(find.text('Save plan'));
    expect(saved, 0);

    await pumpOnPhone(tester, ClearanceSaveBar(ticked: 2, total: 20, busy: false, onSave: () => saved++));
    await tester.tap(find.text('Save plan'));
    expect(saved, 1);
  });

  testWidgets('the job sheet shows both vessels, the change note and the details; Update only for an editor',
      (tester) async {
    const check = EtaCheck(saleOrderId: 7, leg: 'OFF', vesselName: 'HANOVER EXPRESS',
        currentEta: '2026-11-19T13:15', portEta: '2026-11-19T15:30', etaDiffers: true, portLabel: 'PTP');
    var updated = 0;
    Widget sheet(VoidCallback? onUpdate) => ClearanceJobSheet(
        job: v2v, side: ClearanceSide.off, changes: const [check], today: today,
        loadingVessel: 'CMA CGM ANTOINE DE SAINT EXUPERY (CONTAINER VESSEL)', onUpdate: onUpdate);

    await pumpOnPhone(tester, sheet(() => updated++));
    expect(find.text('PTP changed the ETA: 15:30, was 13:15 (2h 15m later)'), findsOneWidget);
    expect(find.text('Offload from · HANOVER EXPRESS'), findsOneWidget);
    expect(find.textContaining('Then onboard · CMA CGM ANTOINE'), findsOneWidget);
    expect(find.text('LEKHA M'), findsOneWidget);
    expect(find.text('30 cartons'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Update job'));
    expect(updated, 1);

    await pumpOnPhone(tester, sheet(null));
    expect(find.text('Update job'), findsNothing);
  });

  testWidgets('the Vessel Status shows on the job row and the job sheet, each vessel its own', (tester) async {
    final withStatus = job({
      'Offvesselname': 'HANOVER EXPRESS', 'OVesselStatus': 'ON ARRIVAL',
      'Loadingvesselname': 'MSC ANNA', 'LVesselStatus': 'PUMPING', 'JobStatus': 'WAITING FOR L-VESSEL',
    });
    await pumpOnPhone(tester, ClearanceJobRow(job: withStatus, side: ClearanceSide.off, onTap: () {}, onTick: (_) {}));
    expect(find.text('ON ARRIVAL'), findsOneWidget);
    expect(find.text('PUMPING'), findsNothing);
    expect(tester.takeException(), isNull);

    await pumpOnPhone(tester, ClearanceJobRow(job: withStatus, side: ClearanceSide.loading, onTap: () {}, onTick: (_) {}));
    expect(find.text('PUMPING'), findsOneWidget);

    // a job with no status shows nothing more
    await pumpOnPhone(tester, ClearanceJobRow(job: v2v, side: ClearanceSide.off, onTap: () {}, onTick: (_) {}));
    expect(find.text('ON ARRIVAL'), findsNothing);

    await pumpOnPhone(tester, ClearanceJobSheet(
        job: withStatus, side: ClearanceSide.off, changes: const [], today: today, loadingVessel: 'MSC ANNA'));
    expect(find.text('ON ARRIVAL'), findsOneWidget);
    expect(find.text('PUMPING'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on a vessel name copies the name alone', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpOnPhone(tester, ClearanceVesselHeader(group: groupByVessel([v2v]).first, today: today));
    await tester.tap(find.text('HANOVER EXPRESS'));
    await tester.pump();
    expect(copied, ['HANOVER EXPRESS']);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    // the sheet shows the vessel with its type, and copies the name only
    await pumpOnPhone(tester, ClearanceJobSheet(
        job: v2v, side: ClearanceSide.off, changes: const [], today: today,
        loadingVessel: 'CMA CGM ANTOINE DE SAINT EXUPERY (CONTAINER VESSEL)'));
    await tester.tap(find.textContaining('Then onboard · CMA CGM ANTOINE'));
    await tester.pump();
    expect(copied.last, 'CMA CGM ANTOINE DE SAINT EXUPERY');
    await tester.pump(const Duration(seconds: 2));
  });
}
