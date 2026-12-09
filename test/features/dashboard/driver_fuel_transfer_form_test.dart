import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/fuel/fuel_transfer_api.dart';
import 'package:maleva/features/dashboard/common_tabs/fuelentry/view/driver_fuel_transfer.dart';

FuelTransferLookups lookups({bool ready = true, int? myTruckId = 3}) => FuelTransferLookups.fromJava({
      'ready': ready,
      'ports': ['WESTPORT', 'PTP'],
      'vehicles': [
        {'id': 3, 'name': 'JWS 7151', 'kind': 'OWN_TRUCK'},
        {'id': 5, 'name': 'VBC 1100', 'kind': 'OWN_TRUCK'},
        {'id': 9, 'name': 'FL 02', 'kind': 'FORKLIFT', 'homePort': 'WESTPORT'},
      ],
      'people': [
        {'key': 'E4', 'employeeId': 4, 'name': 'ALI', 'kind': 'EMPLOYEE'},
        {'key': 'D7', 'driverId': 7, 'name': 'RAVI', 'kind': 'DRIVER'},
      ],
      'me': 'D7',
      'myTruckId': myTruckId,
    });

/// The driver's fuel transfer form (change ft1-fuel-transfer).
void main() {
  final saved = <Map<String, dynamic>>[];
  String? refusal;

  Future<void> pump(WidgetTester tester, FuelTransferLookups l, {double width = 800}) async {
    tester.view.physicalSize = Size(width, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DriverFuelTransferForm(
          lookups: l,
          now: DateTime(2026, 11, 30, 9, 5),
          onSave: (body) async {
            saved.add(body);
            return refusal;
          },
        ),
      ),
    ));
  }

  ElevatedButton saveButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byKey(const Key('fuel-transfer-save')));

  setUp(() {
    saved.clear();
    refusal = null;
  });

  testWidgets('shows the own truck and the signed-in driver as done by', (tester) async {
    await pump(tester, lookups());
    expect(find.text('JWS 7151'), findsOneWidget);
    expect(find.text('RAVI'), findsOneWidget);
    expect(find.text('30/11/2026'), findsOneWidget);
    expect(find.text('09:05'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('fits a 360 px phone', (tester) async {
    await pump(tester, lookups(myTruckId: null), width: 360);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no truck: message and save off', (tester) async {
    await pump(tester, lookups(myTruckId: null));
    expect(find.text(fuelTransferNoTruck), findsWidgets);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('office update not run: message and save off', (tester) async {
    await pump(tester, lookups(ready: false));
    expect(find.text(fuelTransferNotReady), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('save without the port and vehicle says what is missing', (tester) async {
    await pump(tester, lookups());
    await tester.tap(find.byKey(const Key('fuel-transfer-save')));
    await tester.pump();
    expect(find.text('Choose the port'), findsWidgets);
    expect(saved, isEmpty);
  });

  testWidgets('a forklift fills its port; save posts the body', (tester) async {
    await pump(tester, lookups());
    await tester.tap(find.byKey(const Key('fuel-transfer-to')));
    await tester.pumpAndSettle();
    // forklifts first, never the own truck
    expect(find.text('JWS 7151'), findsOneWidget);
    await tester.tap(find.text('FL 02 (Forklift)').last);
    await tester.pumpAndSettle();
    expect(find.text('WESTPORT'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('fuel-transfer-litres')), '1200');
    await tester.tap(find.byKey(const Key('fuel-transfer-save')));
    await tester.pump();
    expect(find.text('Litres look too high (max 1000)'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('fuel-transfer-litres')), '45.5');
    await tester.tap(find.byKey(const Key('fuel-transfer-save')));
    await tester.pumpAndSettle();
    expect(saved.single, {
      'id': null, 'at': '2026-11-30T09:05:00', 'port': 'WESTPORT', 'fromTruckId': 3, 'toTruckId': 9, 'litres': 45.5,
      'doneByEmployeeId': null, 'doneByDriverId': 7, 'remarks': '', 'photoPath': null,
    });
  });

  testWidgets('the server refusal is shown in the form', (tester) async {
    refusal = 'Fuel can be given only from your own truck.';
    await pump(tester, lookups());
    await tester.tap(find.byKey(const Key('fuel-transfer-to')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VBC 1100').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fuel-transfer-port')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PTP').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fuel-transfer-litres')), '20');
    await tester.tap(find.byKey(const Key('fuel-transfer-save')));
    await tester.pumpAndSettle();
    expect(saved.single['port'], 'PTP');
    expect(find.text('Fuel can be given only from your own truck.'), findsOneWidget);
  });
}
