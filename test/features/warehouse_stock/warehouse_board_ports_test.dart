import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_board.dart';

class _ManyPortsApi extends WarehouseStockApi {
  _ManyPortsApi() : super(Dio(), companyId: () => 1);

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async => WarehouseBoard.fromJava(const {
        'today': '2026-11-26',
        'ports': ['WESTPORT', 'NORTHPORT', 'SOUTHPORT', 'PORT KLANG', 'PASIR GUDANG', 'TANJUNG PELEPAS'],
        'numbers': {'inStoreItems': 1, 'inStorePieces': 1, 'waitingLong': 0, 'missingStockIn': 0},
      });
}

void main() {
  testWidgets('a long ports line wraps on a phone instead of overflowing (owner 2026-11-26)', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: WarehouseBoardView(api: _ManyPortsApi(), onOpenJob: (_) {}))),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wb-ports')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
