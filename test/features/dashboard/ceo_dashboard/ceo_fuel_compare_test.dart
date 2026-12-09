import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/data/ceo_fuel_compare.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/view/ceo_fuel_compare_tab.dart';

import '../../../support/local_fonts.dart';

FuelFill fill(Map<String, dynamic> over) => FuelFill.fromJava({
      'id': 1, 'cNumberDisplay': 'FE1', 'saleDate': '2026-11-01', 'truckRefId': 1, 'truckName': 'JXX 1',
      'driverName': 'RAJ', 'aliter': 0, 'aAmount': 0, 'pliter': 0, 'pAmount': 0, 'gliter': 0, 'gAmount': 0,
      ...over,
    });

/// Fuel by truck (owner 2026-11-19): driver app, Petron and GPS side by side, and the differences.
void main() {
  setUpAll(installLocalTestFonts);

  test('adds driver, Petron and GPS per truck and the differences', () {
    final truck = FuelCompare.byTruck([
      fill({'aliter': 100, 'aAmount': 200, 'pliter': 110, 'pAmount': 220, 'gliter': 95, 'gAmount': 190}),
      fill({'id': 2, 'aliter': 50, 'aAmount': 100, 'pliter': 50, 'pAmount': 100, 'gliter': 48, 'gAmount': 96}),
    ]).single;
    expect(truck.fills.length, 2);
    expect((truck.driver.litres, truck.driver.amount), (150, 300));
    expect((truck.petron.litres, truck.petron.amount), (160, 320));
    expect((truck.gps.litres, truck.gps.amount), (143, 286));
    expect((truck.petronVsDriver.litres, truck.petronVsDriver.amount), (10, 20));
    expect((truck.petronVsGps.litres, truck.petronVsGps.amount), (17, 34));
  });

  test('never counts a missing Petron or GPS figure as a difference', () {
    final total = FuelCompare([
      fill({'aliter': 100, 'aAmount': 200}),
      fill({'id': 2, 'aliter': 60, 'aAmount': 120, 'pliter': 60, 'pAmount': 120}),
    ]);
    expect(total.petronFills, 1);
    expect(total.gpsFills, 0);
    expect(total.petronVsDriver.litres, 0);
    expect(total.petronVsGps.amount, 0);
  });

  test('the truck with the biggest Petron-over-GPS amount is first', () {
    final trucks = FuelCompare.byTruck([
      fill({'truckRefId': 1, 'truckName': 'A', 'aliter': 10, 'pliter': 10, 'pAmount': 20, 'gliter': 10, 'gAmount': 20}),
      fill({'id': 2, 'truckRefId': 2, 'truckName': 'B', 'aliter': 10, 'pliter': 30, 'pAmount': 60, 'gliter': 10, 'gAmount': 20}),
      fill({'id': 3, 'truckRefId': 0, 'truckName': '', 'aliter': 5}),
    ]);
    expect(trucks.map((t) => t.truckName), ['B', 'A', 'NO TRUCK']);
  });

  testWidgets('the card shows the three sources and the differences, on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final compare = FuelCompare([
      fill({'aliter': 100, 'aAmount': 200, 'pliter': 110, 'pAmount': 220}),
    ]);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: FuelCompareCard(title: 'JXX 1', subtitle: '1 fill', compare: compare))));
    expect(find.text('100.00 L'), findsOneWidget);
    expect(find.text('RM 220.00'), findsOneWidget);
    expect(find.text('not entered'), findsOneWidget); // GPS
    expect(find.text('+10.00 L'), findsOneWidget);
    expect(find.text('+RM 20.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
