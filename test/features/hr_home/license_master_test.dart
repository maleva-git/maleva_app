import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/fleet/license_master_api.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/hr_home/license_master_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rows as the backend's LicenseRow writes them (made-up names, no live data).
List<Map<String, dynamic>> _json() => [
      {'id': 1, 'lDate': '2026-01-05', 'licenseName': 'TRADING PERMIT', 'expiryDate': '2026-11-01', 'category': 'LICENSE', 'active': 1},
      {'id': 2, 'lDate': '2026-02-10', 'licenseName': 'WAREHOUSE LEASE', 'expiryDate': '2027-02-10', 'category': 'AGREEMENT', 'active': 1},
      {'id': 3, 'lDate': '2025-03-01', 'licenseName': 'OLD PERMIT', 'expiryDate': '2025-12-31', 'category': null, 'active': 0},
    ];

class _FakeApi extends LicenseMasterApi {
  _FakeApi() : super(Dio(), companyId: () => 1);

  List<LicenseRecord> rows = _json().map(LicenseRecord.fromJson).toList();
  final saved = <Map<String, Object?>>[];
  final deleted = <int>[];

  @override
  Future<List<LicenseRecord>> list() async => List.of(rows);

  @override
  Future<LicenseRecord> save({
    int? id,
    required DateTime lDate,
    required String licenseName,
    required DateTime expiryDate,
    String? category,
    bool active = true,
  }) async {
    saved.add({'id': id, 'name': licenseName, 'category': category, 'active': active});
    return rows.first;
  }

  @override
  Future<void> delete(int id) async {
    deleted.add(id);
    rows = rows.where((r) => r.id != id).toList();
  }
}

void main() {
  final today = DateTime(2026, 11, 30);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'hr', 'role_id': 800});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  group('LicenseRecord', () {
    final rows = _json().map(LicenseRecord.fromJson).toList();

    test('reads the Java fields as they are', () {
      final r = rows.first;
      expect(r.id, 1);
      expect(r.licenseName, 'TRADING PERMIT');
      expect(r.expiryDate, DateTime(2026, 11, 1));
      expect(r.category, 'LICENSE');
      expect(r.isActive, isTrue);
      expect(rows[2].category, isNull);
      expect(rows[2].isActive, isFalse);
    });

    test('is expired only after the expiry day', () {
      expect(rows.first.isExpired(today), isTrue);
      expect(rows[1].isExpired(today), isFalse);
      final todayRow = LicenseRecord.fromJson(const {'id': 9, 'licenseName': 'X', 'expiryDate': '2026-11-30'});
      expect(todayRow.isExpired(today), isFalse);
    });

    test('filters by name, category and expiry range like the web', () {
      expect(filterLicences(rows, search: 'permit').map((r) => r.id), [1, 3]);
      expect(filterLicences(rows, category: 'AGREEMENT').map((r) => r.id), [2]);
      expect(
        filterLicences(rows, expiryFrom: DateTime(2026, 1, 1), expiryTo: DateTime(2026, 12, 31)).map((r) => r.id),
        [1],
      );
    });
  });

  testWidgets('lists licences, filters, edits and deletes', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: LicenseMasterPage(api: api, today: today)));
    await tester.pumpAndSettle();

    expect(find.text('License Master'), findsOneWidget);
    expect(find.text('TRADING PERMIT'), findsOneWidget);
    expect(find.text('WAREHOUSE LEASE'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('licence_search')), 'lease');
    await tester.pumpAndSettle();
    expect(find.text('TRADING PERMIT'), findsNothing);
    expect(find.text('WAREHOUSE LEASE'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('licence_search')), '');
    await tester.pumpAndSettle();

    // Edit: turn the licence off and update.
    await tester.tap(find.byKey(const Key('licence_1')));
    await tester.pumpAndSettle();
    expect(find.text('Edit licence'), findsOneWidget);
    await tester.tap(find.byKey(const Key('licence_active')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('licence_save')));
    await tester.pumpAndSettle();
    expect(api.saved.single, {'id': 1, 'name': 'TRADING PERMIT', 'category': 'LICENSE', 'active': false});

    // Delete after the confirm step.
    await tester.tap(find.byKey(const Key('licence_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('licence_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(api.deleted, [2]);
    expect(find.text('WAREHOUSE LEASE'), findsNothing);
  });

  testWidgets('a new licence needs a name', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: LicenseMasterPage(api: api, today: today)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('licence_add')));
    await tester.pumpAndSettle();
    expect(find.text('Add licence'), findsWidgets);
    expect(find.byKey(const Key('licence_active')), findsNothing);
    await tester.tap(find.byKey(const Key('licence_save')));
    await tester.pumpAndSettle();
    expect(api.saved, isEmpty);
    expect(find.text('Enter the licence name'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('licence_name')), '  NEW PERMIT ');
    await tester.tap(find.byKey(const Key('licence_save')));
    await tester.pumpAndSettle();
    expect(api.saved.single['name'], 'NEW PERMIT');
    expect(api.saved.single['id'], isNull);
  });
}
