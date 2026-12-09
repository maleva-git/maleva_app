import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/job_warehouse_strip.dart';

class _FakeApi extends WarehouseStockApi {
  _FakeApi(this.items) : super(Dio(), companyId: () => 1);

  final List<WarehouseStockItem> items;
  final asked = <int>[];

  @override
  Future<List<WarehouseStockItem>> byJob(int saleOrderId) async {
    asked.add(saleOrderId);
    return items;
  }
}

void main() {
  testWidgets("the job's WR numbers show on the sale order (owner 2026-11-17)", (tester) async {
    final api = _FakeApi([
      WarehouseStockItem.fromJava({
        'id': 2,
        'runningNo': 'WR-2026-0002',
        'whereStored': 'Rack 3',
        'status': 'PART_OUT',
        'piecesTotal': 10,
        'piecesLeft': 4,
      }),
    ]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: JobWarehouseStrip(saleOrderId: 23622, api: api))));
    await tester.pump();
    expect(api.asked, [23622]);
    expect(find.text('Warehouse:'), findsOneWidget);
    expect(find.text('WR-2026-0002 · Rack 3'), findsOneWidget);
  });

  testWidgets('a job with no warehouse entry shows nothing', (tester) async {
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: JobWarehouseStrip(saleOrderId: 1, api: _FakeApi(const [])))));
    await tester.pump();
    expect(find.byKey(const Key('job-warehouse')), findsNothing);
  });
}
