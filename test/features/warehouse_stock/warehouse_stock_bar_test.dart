import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_missing_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_bar.dart';

class _FakeApi extends WarehouseStockApi {
  _FakeApi() : super(Dio(), companyId: () => 1);

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async => WarehouseBoard.fromJava(const {
        'today': '2026-11-27',
        'ports': ['WESTPORT'],
        'numbers': {'inStoreItems': 10, 'missingStockIn': 2},
        'missing': [
          {'saleOrderId': 1, 'jobNo': 'MY002607064', 'customerName': 'BEN LINE AGENCIES (M) SDN BHD',
            'vessel': 'TONGA CHIEF', 'portName': 'WESTPORT', 'since': '2026-11-25'},
          {'saleOrderId': 2, 'jobNo': 'MY002607017', 'customerName': 'PREMIUM LOGISTICS SDN BHD',
            'vessel': 'KMTC DUBAI', 'portName': 'WESTPORT', 'since': '2026-11-23'},
        ],
      });
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'officer', 'role_id': 500});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
  });

  testWidgets('boarding officers (500, 600) see the Warehouse Stock In button; a transport desk does not (owner 2026-11-26)',
      (tester) async {
    Future<void> pump(int role) =>
        tester.pumpWidget(MaterialApp(home: Scaffold(body: WarehouseStockBar(roleId: role, api: _FakeApi()))));
    await pump(500);
    expect(find.text('Warehouse Stock In'), findsOneWidget);
    await pump(600);
    expect(find.byKey(const ValueKey('warehouse-stock-bar')), findsOneWidget);
    await pump(1000);
    expect(find.byKey(const ValueKey('warehouse-stock-bar')), findsNothing);
    expect(find.byKey(const ValueKey('warehouse-missing-bar')), findsNothing);
  });

  testWidgets('a boarding officer sees how many jobs miss their stock in and opens the list (owner 2026-11-27)',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WarehouseStockBar(roleId: 500, api: _FakeApi()))));
    await tester.pump();
    expect(find.text('Missing stock in (2)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('warehouse-missing-bar')));
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseMissingPage), findsOneWidget);
    expect(find.text('MY002607064'), findsOneWidget);
    expect(find.text('2 jobs'), findsOneWidget);
  });
}
