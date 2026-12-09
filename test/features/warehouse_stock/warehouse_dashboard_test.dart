import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/auth/presentation/dashboard_routes.dart';
import 'package:maleva/features/warehouse_stock/warehouse_dashboard_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends WarehouseStockApi {
  _FakeApi() : super(Dio(), companyId: () => 1);

  @override
  Future<List<WarehouseStockChange>> changes(int id) async => const [];

  int listCalls = 0;

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async => WarehouseBoard.fromJava(const {
        'today': '2026-11-17',
        'ports': ['WESTPORT'],
        'numbers': {'inStoreItems': 12, 'inStorePieces': 40, 'waitingLong': 4, 'missingStockIn': 0},
        'shipsComing': [
          {
            'id': 2,
            'runningNo': 'WR-2026-0002',
            'jobNo': 'MY002606846',
            'customerName': 'RIO',
            'whereStored': 'Rack 3',
            'days': 7,
            'piecesLeft': 4,
            'piecesTotal': 10,
            'forShip': 'WAN HAI 523',
            'shipDate': '2026-11-18',
            'shipTime': '14:30'
          }
        ],
        'week': [
          {'day': '2026-11-16', 'ins': 1, 'outs': 0},
          {'day': '2026-11-17', 'ins': 2, 'outs': 1},
        ],
        'ages': {'fresh': 6, 'middle': 2, 'old': 4},
      });
  final searches = <(String, WarehouseStockFilter)>[];

  @override
  Future<List<WarehouseJob>> jobs(String q) async => const [];

  @override
  Future<List<WarehouseStockItem>> list(
      {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async {
    listCalls++;
    searches.add((q, status));
    return const [];
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'ali', 'role_id': 700});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  test('role 700 opens the warehouse dashboard route', () {
    expect(dashboardRouteFor(isDriver: false, roleId: 700, permissionId: 0), warehouseDashboardPath);
  });

  test('the greeting follows the time of day', () {
    expect(WarehouseDashboardPage.greeting(DateTime(2026, 11, 17, 8)), 'Good morning');
    expect(WarehouseDashboardPage.greeting(DateTime(2026, 11, 17, 13)), 'Good afternoon');
    expect(WarehouseDashboardPage.greeting(DateTime(2026, 11, 17, 19)), 'Good evening');
  });

  int openTab(WidgetTester tester) => tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

  testWidgets('shows the greeting and the two buttons, and no side menu (owner 2026-11-20)', (tester) async {
    await tester.pumpWidget(MaterialApp(home: WarehouseDashboardPage(api: _FakeApi())));
    expect(find.textContaining(', ali'), findsOneWidget);
    expect(find.text('Stock in'), findsOneWidget);
    expect(find.text('Stored cargo'), findsOneWidget);
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byTooltip('Sign out'), findsOneWidget);
  });

  testWidgets('Stock in opens Warehouse Stock In on the Stock in tab', (tester) async {
    await tester.pumpWidget(MaterialApp(home: WarehouseDashboardPage(api: _FakeApi())));
    await tester.tap(find.byKey(const Key('warehouse_stock_in')));
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseStockPage), findsOneWidget);
    expect(openTab(tester), 0);
  });

  testWidgets('Stored cargo opens Warehouse Stock In on the Stored tab', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: WarehouseDashboardPage(api: api)));
    await tester.tap(find.byKey(const Key('warehouse_stored')));
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseStockPage), findsOneWidget);
    expect(openTab(tester), 1);
    expect(api.listCalls, greaterThan(0), reason: 'the Stored list is loaded');
  });

  testWidgets('the page still opens on Stock in by default', (tester) async {
    await tester.pumpWidget(MaterialApp(home: WarehouseStockPage(api: _FakeApi())));
    await tester.pumpAndSettle();
    expect(openTab(tester), 0);
  });

  testWidgets('Find a job opens Stored searched for the typed job with All (owner 2026-11-17)', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: WarehouseDashboardPage(api: api)));

    // nothing typed: asks for a job number, stays on the home
    await tester.tap(find.byKey(const Key('warehouse_job_search_go')));
    await tester.pump();
    expect(find.text('Type a job number first.'), findsOneWidget);
    expect(find.byType(WarehouseStockPage), findsNothing);

    await tester.enterText(find.byKey(const Key('warehouse_job_search')), '  my002606803 ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseStockPage), findsOneWidget);
    expect(openTab(tester), 1);
    expect(api.searches.first, ('MY002606803', WarehouseStockFilter.all));
  });

  test('the typed job number is trimmed, upper-case and at most 50 letters', () {
    expect(warehouseCleanJobNo('  my002606803 '), 'MY002606803');
    expect(warehouseCleanJobNo('   '), '');
    expect(warehouseCleanJobNo('x' * 80).length, 50);
  });

  testWidgets('the home shows the port, the numbers and what needs attention in words (owner 2026-11-17)',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: WarehouseDashboardPage(api: _FakeApi())));
    await tester.pumpAndSettle();
    expect(find.text('Westport'), findsOneWidget);
    expect(find.text('12'), findsWidgets);
    expect(find.text('Needs you · over 30 days'), findsOneWidget);
    // version 2: the 7-day movement and cargo age
    expect(find.text('Last 7 days · 3 stock in · 1 stock out'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Tue: 2 in, 1 out')), findsOneWidget);
    expect(find.text('12 entries in store'), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('Tomorrow ETB 14:30'), findsOneWidget);
    expect(find.textContaining('4 of 10 left'), findsWidgets);
    expect(find.text('Every job AT WAREHOUSE has its stock in. Well done.'), findsOneWidget);
  });

  test('ports and ship day read simply', () {
    expect(warehousePortsLabel(const []), 'All ports');
    expect(warehousePortsLabel(const ['WESTPORT', 'PTP']), 'Westport, Ptp');
    expect(warehouseShipDayText('2026-11-17', '2026-11-17'), 'Today');
    expect(warehouseShipDayText('2026-11-19', '2026-11-17'), 'In 2 days');
    expect(warehouseWeekday('2026-11-17'), 'Tue');
    expect(warehousePercent(4, 12), 33);
    expect(warehousePercent(1, 0), 0);
  });
}
