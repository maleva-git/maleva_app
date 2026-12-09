import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/fleet/fleet_maintenance.dart';
import 'package:maleva/core/fleet/fleet_maintenance_api.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/hr_home/fleet_expiry_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Java answer as the backend's MaintenanceDashboardDto writes it (made-up names, no live data).
Map<String, dynamic> _json() => {
      'asOf': '2026-11-27',
      'horizonDays': 10,
      'criticalDays': 5,
      'activeTrucks': 30,
      'activeDrivers': 42,
      'trucksNeedingAttention': 1,
      'driversNeedingAttention': 2,
      'alerts': [
        {'entityType': 'DRIVER', 'entityId': 7, 'entityName': 'DRIVER A', 'entityRef': 'L123', 'category': 'Licence',
         'group': 'DOCUMENT', 'expiryDate': '2026-11-20', 'daysRemaining': -7, 'severity': 'EXPIRED'},
        {'entityType': 'TRUCK', 'entityId': 3, 'entityName': 'ABC 1234', 'entityRef': 'ABC 1234', 'category': 'Insurance',
         'group': 'DOCUMENT', 'expiryDate': '2026-11-29', 'daysRemaining': 2, 'severity': 'CRITICAL'},
        {'entityType': 'DRIVER', 'entityId': 7, 'entityName': 'DRIVER A', 'entityRef': 'L123', 'category': 'PTP Pass',
         'group': 'PORT_PASS', 'expiryDate': '2026-12-04', 'daysRemaining': 7, 'severity': 'WARNING'},
        {'entityType': 'DRIVER', 'entityId': 9, 'entityName': 'DRIVER B', 'entityRef': null, 'category': 'GDL',
         'group': 'DOCUMENT', 'expiryDate': '2026-12-01', 'daysRemaining': 4, 'severity': 'CRITICAL'},
      ],
    };

class _FakeApi extends FleetMaintenanceApi {
  _FakeApi() : super(Dio(), companyId: () => 1);

  @override
  Future<FleetMaintenance> dashboard() async => FleetMaintenance.fromJson(_json());

  @override
  Future<PeopleHome> peopleHome() async => PeopleHome.fromJson(const {'activeEmployees': 50, 'activeDrivers': 42});
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'hr', 'role_id': 800});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  group('FleetMaintenance', () {
    final data = FleetMaintenance.fromJson(_json());

    test('reads the Java fields as they are', () {
      expect(data.activeDrivers, 42);
      expect(data.alerts, hasLength(4));
      final a = data.alerts.first;
      expect(a.entity, ExpiryEntity.driver);
      expect(a.kind, ExpiryKind.document);
      expect(a.severity, ExpirySeverity.expired);
      expect(a.expiryDate, DateTime(2026, 11, 20));
      expect(data.alerts[2].kind, ExpiryKind.portPass);
    });

    test('counts per record type and colour', () {
      expect(data.count(ExpiryEntity.driver, ExpirySeverity.expired), 1);
      expect(data.count(ExpiryEntity.driver, ExpirySeverity.critical), 1);
      expect(data.count(ExpiryEntity.driver, ExpirySeverity.warning), 1);
      expect(data.count(ExpiryEntity.truck, ExpirySeverity.critical), 1);
    });

    test('groups by driver, worst colour and soonest day first', () {
      final groups = groupByEntity(data.of(ExpiryEntity.driver));
      expect(groups.map((g) => g.name), ['DRIVER A', 'DRIVER B']);
      expect(groups.first.alerts, hasLength(2));
      expect(groups.first.worst, ExpirySeverity.expired);
      expect(groups.first.soonest, -7);
    });

    test('an empty answer is an empty board', () {
      final empty = FleetMaintenance.fromJson(const {});
      expect(empty.alerts, isEmpty);
      expect(empty.horizonDays, 10);
    });

    test('says the days in words', () {
      expect(describeDays(-1), '1 day overdue');
      expect(describeDays(-3), '3 days overdue');
      expect(describeDays(0), 'Expires today');
      expect(describeDays(1), 'Tomorrow');
      expect(describeDays(6), 'In 6 days');
    });
  });

  testWidgets('Driver Maintenance shows counters, drivers, and filters by colour', (tester) async {
    await tester.pumpWidget(MaterialApp(home: FleetExpiryPage(focus: ExpiryEntity.driver, api: _FakeApi())));
    await tester.pumpAndSettle();

    expect(find.text('Driver Maintenance'), findsOneWidget);
    expect(find.text('2 of 42 drivers'), findsOneWidget);
    expect(find.text('DRIVER A'), findsOneWidget);
    expect(find.text('DRIVER B'), findsOneWidget);
    expect(find.text('ABC 1234'), findsNothing);

    await tester.tap(find.text('Expired'));
    await tester.pumpAndSettle();
    expect(find.text('DRIVER A'), findsOneWidget);
    expect(find.text('DRIVER B'), findsNothing);

    await tester.tap(find.text('Trucks (1)'));
    await tester.pumpAndSettle();
    expect(find.text('No truck needs attention'), findsOneWidget);
  });
}
