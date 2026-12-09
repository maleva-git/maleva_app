import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/vessel_schedule/job_time_change_mark.dart';
import 'package:maleva/features/vessel_schedule/vessel_schedule_api.dart';
import 'package:maleva/features/vessel_schedule/vessel_schedule_tab.dart';

/// Answers from memory and keeps what was sent.
class _FakeApi extends VesselScheduleApi {
  _FakeApi() : super(Dio());

  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> changes = [];
  List<Map<String, dynamic>> legs = [];
  final saved = <List<Map<String, dynamic>>>[];
  final seen = <List<int>>[];

  @override
  Future<List<Map<String, dynamic>>> list() async => rows;
  @override
  Future<List<Map<String, dynamic>>> openTimeChanges() async => changes;
  @override
  Future<List<Map<String, dynamic>>> jobLegs(int id) async => legs;
  @override
  Future<List<Map<String, dynamic>>> history(int id) async => [];
  @override
  Future<void> save(List<Map<String, dynamic>> rows) async => saved.add(rows);
  @override
  Future<void> markSeen(List<int> ids) async {
    seen.add(ids);
    changes = [];
  }
}

const _anna = {'id': 7, 'vesselName': 'MSC ANNA', 'scn': 'KD1234', 'port': 'WESTPORT', 'eta': '2026-11-15T08:00:00', 'etd': '2026-11-16T17:00:00', 'jobCount': 2};
const _ever = {'id': 8, 'vesselName': 'EVER GIVEN', 'scn': 'KD8', 'port': 'PTP', 'eta': '2026-11-12T08:00:00', 'jobCount': 0};
const _change = {
  'id': 1, 'vesselEntryId': 7, 'vesselName': 'MSC ANNA', 'saleOrderId': 501, 'jobNo': 'JB-501', 'leg': 'LOADING', 'picName': 'PUVI',
  'oldEta': '2026-11-15T08:00:00', 'newEta': '2026-11-17T06:30:00', 'changedByName': 'RAJA', 'changedAt': '2026-11-11T14:00:00',
  'reason': 'Port delay', 'mine': true, 'canMarkSeen': true, 'forLeader': false,
};

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  final now = DateTime(2026, 11, 11, 10);

  testWidgets('lists the vessels by nearest ETA with their jobs', (tester) async {
    final api = _FakeApi()..rows = [_anna, _ever];
    await tester.pumpWidget(_app(VesselScheduleTab(api: api, now: () => now)));
    await tester.pumpAndSettle();

    final ever = tester.getTopLeft(find.text('EVER GIVEN')).dy;
    final anna = tester.getTopLeft(find.text('MSC ANNA')).dy;
    expect(ever, lessThan(anna));
    expect(find.text('2 open jobs'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
  });

  testWidgets('shows the times changed on my jobs on top and marks them seen', (tester) async {
    final api = _FakeApi()
      ..rows = [_anna]
      ..changes = [_change];
    await tester.pumpWidget(_app(VesselScheduleTab(api: api, now: () => now)));
    await tester.pumpAndSettle();

    expect(find.text('Vessel time changed on your jobs'), findsOneWidget);
    expect(find.text('ETA 15 Nov 08:00 → 17 Nov 06:30'), findsOneWidget);
    expect(find.text('Reason: Port delay'), findsOneWidget);
    expect(find.text('Your jobs: JB-501'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Seen'));
    await tester.pumpAndSettle();
    expect(api.seen, [
      [1]
    ]);
    expect(find.text('Vessel time changed on your jobs'), findsNothing);
  });

  testWidgets('a quick shift moves ETA and ETD; Save asks which jobs follow and sends the ticked ones', (tester) async {
    final api = _FakeApi()
      ..rows = [_anna]
      ..legs = [
        {'saleOrderId': 501, 'jobNo': 'JB-501', 'leg': 'LOADING', 'scn': '', 'eta': '2026-11-15T08:00:00', 'status': 'ARRIVED', 'picName': 'PUVI', 'sameVoyage': true},
        {'saleOrderId': 640, 'jobNo': 'JB-640', 'leg': 'OFF', 'scn': 'KD9999', 'eta': '2026-12-02T10:00:00', 'status': 'NEW', 'picName': 'SITI', 'sameVoyage': false},
      ];
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(VesselScheduleTab(api: api, now: () => now)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('MSC ANNA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+1d'));
    await tester.pumpAndSettle();
    expect(find.text('16 Nov 08:00'), findsOneWidget);
    expect(find.text('Was 15 Nov 08:00'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Which jobs get the new times?'), findsOneWidget);
    expect(find.text('Same voyage'), findsOneWidget);
    expect(find.text('Other voyage'), findsOneWidget);

    await tester.tap(find.text('Save and change 1 job'));
    await tester.pumpAndSettle();
    expect(api.saved.single.single, {
      'id': 7, 'vesselName': 'MSC ANNA', 'scn': 'KD1234', 'port': 'WESTPORT', 'eta': '2026-11-16T08:00:00', 'etb': null,
      'etd': '2026-11-17T17:00:00', 'jobNo': null,
      'jobLegs': [
        {'saleOrderId': 501, 'leg': 'LOADING'}
      ],
    });
  });

  testWidgets('the job mark shows only on a job with a change not seen', (tester) async {
    final api = _FakeApi()..changes = [_change];
    await VesselTimeChangeStore.instance.refresh(force: true, api: api);
    await tester.pumpWidget(_app(Column(children: [
      JobTimeChangeMark(saleOrderId: 501, api: api),
      JobTimeChangeMark(saleOrderId: 777, api: api),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('Vessel ETA changed'), findsOneWidget);
  });

  testWidgets('the port dropdown shows one port only', (tester) async {
    final api = _FakeApi()..rows = [_anna, _ever];
    await tester.pumpWidget(_app(VesselScheduleTab(api: api, now: () => now)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('All ports'));
    await tester.pumpAndSettle();
    expect(find.text('WESTPORT (1)'), findsOneWidget);
    await tester.tap(find.text('PTP (1)'));
    await tester.pumpAndSettle();

    expect(find.text('EVER GIVEN'), findsOneWidget);
    expect(find.text('MSC ANNA'), findsNothing);
    expect(find.text('All 1'), findsOneWidget);
  });

  testWidgets('warns when a job has another ETA, and Use takes that time for the vessel', (tester) async {
    final api = _FakeApi()
      ..rows = [
        {
          ..._anna,
          'etaDiffers': [
            {'saleOrderId': 502, 'jobNo': 'JB-502', 'leg': 'LOADING', 'eta': '2026-11-20T09:00:00', 'picName': 'LEKHA'}
          ],
        }
      ];
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(VesselScheduleTab(api: api, now: () => now)));
    await tester.pumpAndSettle();
    expect(find.text('1 job has another ETA'), findsOneWidget);

    await tester.tap(find.text('MSC ANNA'));
    await tester.pumpAndSettle();
    expect(find.text('ETA changed on the job, not on the vessel'), findsOneWidget);
    expect(find.text('JB-502 · Loading ETA 20 Nov 09:00 · LEKHA'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Use'));
    await tester.pumpAndSettle();
    expect(find.text('Was 15 Nov 08:00'), findsOneWidget);
    expect(find.text('ETA changed on the job, not on the vessel'), findsNothing);
    expect(api.saved, isEmpty);
  });
}
