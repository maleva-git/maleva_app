import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_missing_list.dart';

WarehouseBoardMissing _row(String jobNo, String vessel, String since) => WarehouseBoardMissing(
    jobNo: jobNo, customerName: 'MASTER / OWNER MV', portName: 'WESTPORT', vessel: vessel, since: since);

final _rows = [
  _row('MY002404451', 'MTT LABUAN', '2024-12-01'),
  _row('MY002500843', 'MTT SAISUNEE', '2025-02-25'),
  _row('MY002607015', 'CMA CGM KAURI', '2026-11-20'),
  _row('MY002501100', 'MTT SAISUNEE', ''),
];

void main() {
  test('every job, newest first by default, oldest on request, no date last (owner 2026-11-26)', () {
    expect(warehouseFilterMissing(_rows, '', WarehouseMissingOrder.newest).map((r) => r.jobNo),
        ['MY002607015', 'MY002500843', 'MY002404451', 'MY002501100']);
    expect(warehouseFilterMissing(_rows, '', WarehouseMissingOrder.oldest).map((r) => r.jobNo),
        ['MY002404451', 'MY002500843', 'MY002607015', 'MY002501100']);
  });

  test('finds by vessel (any case, every word) and by job number', () {
    expect(warehouseFilterMissing(_rows, 'saisunee', WarehouseMissingOrder.newest).length, 2);
    expect(warehouseFilterMissing(_rows, 'mtt lab', WarehouseMissingOrder.newest).single.jobNo, 'MY002404451');
    expect(warehouseFilterMissing(_rows, 'MY002607015', WarehouseMissingOrder.newest).single.vessel, 'CMA CGM KAURI');
  });

  testWidgets('typing a vessel narrows the list; Stock in opens the job', (tester) async {
    String? opened;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: WarehouseMissingList(rows: _rows, onStockIn: (j) => opened = j))),
    ));
    expect(find.text('4 jobs'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('wb-missing-search')), 'kauri');
    await tester.pump();
    expect(find.text('1 of 4 match'), findsOneWidget);
    await tester.tap(find.text('Stock in'));
    expect(opened, 'MY002607015');
  });

  testWidgets('a long list scrolls inside its own box; the box never grows past its height (owner 2026-11-27)',
      (tester) async {
    final many = [
      for (var i = 0; i < 39; i++)
        WarehouseBoardMissing.fromJava({'saleOrderId': i + 1, 'jobNo': 'MY0026070${i.toString().padLeft(2, '0')}',
          'customerName': 'CUSTOMER $i', 'vessel': 'VESSEL $i', 'portName': 'WESTPORT', 'since': '2026-11-${(i % 28 + 1).toString().padLeft(2, '0')}'})
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: WarehouseMissingList(rows: many, onStockIn: (_) {}))),
    ));
    expect(find.text('39 jobs'), findsOneWidget);
    final box = tester.getSize(find.byKey(const ValueKey('wb-missing-box')));
    expect(box.height, lessThanOrEqualTo(warehouseMissingBoxHeight + 16 + 2)); // + the 4 + 12 margin
    final scroll = tester.state<ScrollableState>(find.descendant(
        of: find.byKey(const ValueKey('wb-missing-scroll')), matching: find.byType(Scrollable)));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });
}
