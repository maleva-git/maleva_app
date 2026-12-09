import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_ports_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends WarehouseStockApi {
  _FakeApi() : super(Dio(), companyId: () => 1);

  final asked = <String>[];

  @override
  Future<List<WarehouseTeamPort>> teamPorts() async =>
      const [WarehouseTeamPort(port: 'NORTHPORT', people: 1), WarehouseTeamPort(port: 'WESTPORT', people: 2)];

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async {
    asked.add(port);
    return WarehouseBoard.fromJava({
      'today': '2026-11-17',
      'ports': port.isEmpty ? <String>[] : [port],
      'numbers': {'inStoreItems': 0},
    });
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'boss', 'role_id': 100});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  testWidgets('the admin Warehouse tab lists ports with staff; a port chip shows only that port (owner 2026-11-17)',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WarehousePortsTab(api: api))));
    await tester.pumpAndSettle();
    expect(find.text('All ports'), findsWidgets);
    expect(find.text('Westport · 2'), findsOneWidget);
    expect(find.text('Northport · 1'), findsOneWidget);
    expect(api.asked, ['']);

    await tester.tap(find.byKey(const Key('wpt-port-WESTPORT')));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'WESTPORT');
    expect(find.text('Westport'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wpt-port-all')));
    await tester.pumpAndSettle();
    expect(api.asked.last, '');
  });
}
