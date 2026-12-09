import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/limited_home/limited_access_api.dart';
import 'package:maleva/features/limited_home/limited_home_page.dart';
import 'package:maleva/features/truck_driver_details/truck_driver_details_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Access extends LimitedAccessApi {
  _Access(this.packs) : super(Dio());

  final List<Map<String, dynamic>> packs;

  @override
  Future<MyLimitedAccess> me() async => MyLimitedAccess.fromJava({'limited': true, 'roleId': 1800, 'packs': packs});
}

class _Warehouse extends WarehouseStockApi {
  _Warehouse() : super(Dio(), companyId: () => 1);

  int boards = 0;

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async {
    boards++;
    return WarehouseBoard.fromJava(const {
      'today': '2026-12-04',
      'ports': ['SOUTHPORT'],
      'numbers': {'inStoreItems': 1, 'inStorePieces': 3, 'missingStockIn': 2},
      'missing': [],
    });
  }

  @override
  Future<List<WarehouseJob>> jobs(String q) async => const [];

  @override
  Future<List<WarehouseStockItem>> list(
          {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async =>
      const [];
}

const zb = {
  'key': 'ZB_ENTRY',
  'label': 'ZB entry',
  'menu': [
    {'label': 'New ZB Entry', 'path': '/Billing/zbview'},
    {'label': 'ZB List', 'path': '/Billing/ZBALLVIEW'},
  ],
};
const truck = {
  'key': 'TRUCK_DRIVER_DETAILS',
  'label': 'Truck & Driver Details',
  'menu': [
    {'label': 'Truck & Driver Details', 'path': '/truck-driver-details'},
  ],
};
const warehouse = {
  'key': 'WAREHOUSE_STOCK',
  'label': 'Warehouse',
  'menu': [
    {'label': 'Warehouse Stock In', 'path': '/warehouse-stock-in'},
  ],
};

/// change warehouse-job-ports (owner 2026-12-04): the app ZB entry home is the same dashboard as the web /my-home.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'YAMUNA', 'role_id': 1800});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  Future<void> big(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('pages the app has open in the app; the others open on the web', () {
    expect(LimitedHomePage.appScreenFor('/truck-driver-details'), isA<TruckDriverDetailsPage>());
    expect(LimitedHomePage.appScreenFor('/warehouse-stock-in'), isA<WarehouseStockPage>());
    expect(LimitedHomePage.appScreenFor('/Billing/zbview'), isNull);
    expect(LimitedHomePage.webUrl('/Billing/zbview'), 'https://maleva.my/Billing/zbview');
  });

  testWidgets('a button per page, and My warehouse with the board for the Warehouse job', (tester) async {
    await big(tester);
    final wh = _Warehouse();
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: LimitedHomePage(
            accessApi: _Access([zb, truck, warehouse]), warehouseApi: wh, openWeb: (u) async => opened.add(u))));
    await tester.pumpAndSettle();

    expect(find.textContaining(', YAMUNA'), findsOneWidget);
    for (final path in ['/Billing/zbview', '/Billing/ZBALLVIEW', '/truck-driver-details', '/warehouse-stock-in']) {
      expect(find.byKey(ValueKey('home-$path')), findsOneWidget, reason: path);
    }
    expect(find.text('MY WAREHOUSE'), findsOneWidget);
    expect(find.byKey(const Key('home-stock-in')), findsOneWidget);
    expect(wh.boards, 1, reason: 'the warehouse board is loaded');
    expect(find.text('Missing stock in'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('home-/Billing/zbview')));
    await tester.pump();
    expect(opened, ['https://maleva.my/Billing/zbview']);
  });

  testWidgets('without the Warehouse job: only the buttons', (tester) async {
    await big(tester);
    final wh = _Warehouse();
    await tester.pumpWidget(MaterialApp(home: LimitedHomePage(accessApi: _Access([zb, truck]), warehouseApi: wh)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-/Billing/ZBALLVIEW')), findsOneWidget);
    expect(find.text('MY WAREHOUSE'), findsNothing);
    expect(wh.boards, 0);
  });

  testWidgets('Stock in opens Warehouse Stock In', (tester) async {
    await big(tester);
    await tester.pumpWidget(
        MaterialApp(home: LimitedHomePage(accessApi: _Access([warehouse]), warehouseApi: _Warehouse())));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-stock-in')));
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseStockPage), findsOneWidget);
  });

  testWidgets('no pack yet: a short note', (tester) async {
    await tester.pumpWidget(MaterialApp(home: LimitedHomePage(accessApi: _Access(const []), warehouseApi: _Warehouse())));
    await tester.pumpAndSettle();
    expect(find.textContaining('No pages yet'), findsOneWidget);
  });
}
