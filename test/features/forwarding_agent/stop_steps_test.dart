import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/models/rti_route_activity.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/stop_card.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/models/stop_steps.dart';

/// Owner 2026-11-03: the steps of a stop by its activity (same as Java StopStatusRules).
void main() {
  test('seal stop: PENDING → SEALED, no release no', () {
    expect(stopSteps('SEAL'), [0, 1]);
    expect(stepLabel('SEAL', 1), 'SEALED');
    expect(givesRelease('SEAL'), isFalse);
  });

  test('break seal stop: PENDING → SEAL BROKEN → COMPLETED, gives the release nos', () {
    expect(stopSteps('BREAK SEAL'), [0, 2, 1]);
    expect(stopSteps('BREAK_SEAL').map((s) => stepLabel('BREAK_SEAL', s)), ['PENDING', 'SEAL BROKEN', 'COMPLETED']);
    expect(givesRelease('BREAK_SEAL'), isTrue);
  });

  test('seal and break stop: PENDING → SEALED → SEAL BROKEN → COMPLETED', () {
    expect(stopSteps('SEAL,BREAK_SEAL').map((s) => stepLabel('SEAL,BREAK_SEAL', s)),
        ['PENDING', 'SEALED', 'SEAL BROKEN', 'COMPLETED']);
    expect(givesRelease('Seal-and-break'), isTrue);
  });

  test('K clearance and other stops: PENDING → COMPLETED', () {
    expect(stopSteps('K8 Clearance'), [0, 1]);
    expect(givesRelease('K2 Clearance'), isTrue);
    expect(stopSteps('PICKUP'), [0, 1]);
    expect(stepLabel('PICKUP', 1), 'COMPLETED');
    expect(givesRelease('PICKUP'), isFalse);
  });

  test('the big button offers the next step; none when done', () {
    expect(nextStep('SEAL', 0), 1);
    expect(nextStep('SEAL', 1), isNull);
    expect(nextStep('BREAK_SEAL', 0), 2);
    expect(nextStep('BREAK_SEAL', 2), 1);
    expect(nextStep('SEAL,BREAK_SEAL', 3), 2);
    expect(nextStep('PICKUP', 7), 1);
    expect(activityText('SEAL,BREAK_SEAL'), 'SEAL + BREAK SEAL');
    expect(activityText('k8 clearance'), 'K8 CLEARANCE');
    expect(etaText(null), '—');
    expect(etaText('2026-11-05T10:00:00'), '05 Nov 2026, 10:00 AM');
  });

  testWidgets('the step line shows this stop\'s steps', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: StepLine(activityType: 'BREAK_SEAL', status: 2, steps: [0, 2, 1]))));
    expect(find.text('PENDING'), findsOneWidget);
    expect(find.text('SEAL BROKEN'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);
  });

  testWidgets('the card fits a small phone (360 wide) without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var picked = -1;
    final stop = RtiRouteActivity(
      id: 1, companyRefId: 6, rtiMasterRefId: 9, sequenceNo: 1, locationName: 'WESTPORT GATE 2 VERY LONG PLACE NAME',
      activityType: 'PICKUP', employeeRefId: 0, status: 0, eta: '2026-11-05T10:00:00', remarks: 'Bring the papers',
      active: true, createdBy: '', modifiedBy: '', agentMobileNo: '', fullRoute: 'PKL → WESTPORT → NORTHPORT → SHAH ALAM',
      driverNumber: '0123456789', rtiNumber: 'WXY 1234 - OUTSIDE TRUCK', employeeName: 'KUMAR', rtiMasterRemarks: '',
      marqisStatus: 1);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ListView(children: [StopCard(activity: stop, onStep: (s) => picked = s)]))));
    expect(tester.takeException(), isNull);
    expect(find.text('Mark COMPLETED'), findsOneWidget);
    await tester.tap(find.text('Mark COMPLETED'));
    expect(picked, 1);
  });

  testWidgets('four steps fit a small phone card (296 wide)', (tester) async {
    tester.view.physicalSize = const Size(296, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: StepLine(activityType: 'SEAL,BREAK_SEAL', status: 3, steps: [0, 3, 2, 1]))));
    expect(tester.takeException(), isNull);
  });
}
