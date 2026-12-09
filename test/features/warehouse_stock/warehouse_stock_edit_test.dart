import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_change_history.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_edit_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

WarehouseStockItem item({String status = 'IN', String dateIn = '2026-11-17', int left = 10}) =>
    WarehouseStockItem.fromJava({
      'id': 55,
      'runningNo': 'WR-2026-0002',
      'jobNo': 'MY002606846',
      'customerName': 'RIO LOGISTICS',
      'portName': 'NORTHPORT',
      'berth': 'NORTHPORT- B10',
      'pieces': '10 boxes',
      'whereStored': 'Rack 3',
      'dateIn': dateIn,
      'status': status,
      'piecesTotal': 10,
      'piecesLeft': left,
    });

class FakeApi extends WarehouseStockApi {
  FakeApi() : super(Dio(), companyId: () => 1);

  final edits = <Map<String, Object?>>[];
  final cancels = <String>[];

  @override
  Future<List<String>> ports() async => const ['NORTHPORT- B10', 'PTP-J33'];

  @override
  Future<WarehouseStockResult> edit(int id,
      {required String whereStored,
      required String port,
      String? pieces,
      String? piecesCount,
      required String reason,
      File? photo}) async {
    edits.add({
      'whereStored': whereStored,
      'port': port,
      'pieces': pieces,
      'piecesCount': piecesCount,
      'reason': reason,
      'photo': photo?.path
    });
    return WarehouseStockResult(item(), 'Saved');
  }

  @override
  Future<WarehouseStockResult> cancel(int id, String reason) async {
    cancels.add(reason);
    return WarehouseStockResult(item(status: 'CANCELLED'), 'Cancelled');
  }
}

WarehouseStockChange change(int id, int editNo, String field, String oldValue, String newValue,
        {String action = 'EDIT'}) =>
    WarehouseStockChange.fromJava({
      'id': id,
      'stockId': 55,
      'runningNo': 'WR-2026-0002',
      'jobNo': 'MY002606846',
      'editNo': editNo,
      'action': action,
      'field': field,
      'fieldLabel': field == 'WHERE_STORED'
          ? 'Where stored'
          : field == 'STATUS'
              ? 'Status'
              : 'Port',
      'oldValue': oldValue,
      'newValue': newValue,
      'reason': 'moved for space',
      'changedAt': '2026-11-18T09:15:00',
      'byName': 'Edi',
    });

/// Opens the page the way the item page does (pushed on top of a page), so the back button has somewhere to go.
Future<void> openEdit(WidgetTester tester, WarehouseStockItem it, FakeApi api) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => openWarehouseStockEdit(context, item: it, api: api),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'edi', 'role_id': 700});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  test('edit while in store or part out; pieces and cancel only before a stock out; cancel only the same day', () {
    expect(warehouseCanEdit(item()), isTrue);
    expect(warehouseCanEdit(item(status: 'PART_OUT', left: 4)), isTrue);
    expect(warehouseCanEdit(item(status: 'OUT', left: 0)), isFalse);
    expect(warehouseCanEdit(item(status: 'CANCELLED')), isFalse);
    expect(warehouseCanEditPieces(item(status: 'PART_OUT', left: 4)), isFalse);
    expect(warehouseCanCancel(item(), '2026-11-17'), isTrue);
    expect(warehouseCanCancel(item(), '2026-11-18'), isFalse);
    expect(warehouseCanStockOut(item(status: 'CANCELLED')), isFalse);
    expect(warehouseMalaysiaToday(DateTime.utc(2026, 11, 17, 17, 30)), '2026-11-18');
  });

  test('what will change reads like the log; the same text in other case is no change', () {
    expect(
        warehouseEditChanges(item(),
            whereStored: 'Area B, Rack 7', port: 'PTP-J33', pieces: '10 BOXES', piecesCount: '12', newPhoto: true),
        [
          'Where stored: Rack 3 → Area B, Rack 7',
          'Port: NORTHPORT- B10 → PTP-J33',
          'Number of pieces: 10 → 12',
          'Photo: replaced'
        ]);
    expect(
        warehouseEditChanges(item(status: 'PART_OUT', left: 4),
            whereStored: 'rack 3', port: 'NORTHPORT- B10', pieces: '12', piecesCount: '12', newPhoto: false),
        isEmpty,
        reason: 'pieces are locked after a stock out');
  });

  test('changes are grouped per save; a cancel reads In store → Cancelled', () {
    final saves = warehouseChangeSaves([
      change(3, 2, 'STATUS', 'IN', 'CANCELLED', action: 'CANCEL'),
      change(2, 1, 'PORT', 'NORTHPORT- B10', 'PTP-J33'),
      change(1, 1, 'WHERE_STORED', 'Rack 3', 'Rack 7'),
    ]);
    expect(saves.map((s) => s.length), [1, 2]);
    expect(warehouseChangeText(saves.first.single), 'In store → Cancelled');
    expect(warehouseChangeText(saves.last.last), 'Rack 3 → Rack 7');
  });

  testWidgets('Edit needs a reason, then sends the fields; pieces are sent only before a stock out', (tester) async {
    tall(tester);
    final api = FakeApi();
    await openEdit(tester, item(), api);

    await tester.tap(find.byKey(const Key('wse-save')));
    await tester.pump();
    expect(find.text(warehouseNothingChanged), findsOneWidget);

    await tester.enterText(find.byKey(const Key('wse-where')), 'Area B, Rack 7');
    await tester.pump();
    expect(find.text('• Where stored: Rack 3 → Area B, Rack 7'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wse-save')));
    await tester.pump();
    expect(find.text(warehouseEditReasonNeeded), findsOneWidget);
    expect(api.edits, isEmpty);

    await tester.enterText(find.byKey(const Key('wse-reason')), 'moved for space');
    await tester.tap(find.byKey(const Key('wse-save')));
    await tester.pumpAndSettle();
    expect(api.edits.single, {
      'whereStored': 'Area B, Rack 7',
      'port': 'NORTHPORT- B10',
      'pieces': '10 boxes',
      'piecesCount': '10',
      'reason': 'moved for space',
      'photo': null,
    });
  });

  testWidgets('after a stock out the pieces are locked and not sent; no cancel', (tester) async {
    tall(tester);
    final api = FakeApi();
    await openEdit(tester, item(status: 'PART_OUT', left: 4), api);
    expect(find.byKey(const Key('wse-pieces-locked')), findsOneWidget);
    expect(find.byKey(const Key('wse-cancel-open')), findsNothing);
    await tester.enterText(find.byKey(const Key('wse-where')), 'Rack 9');
    await tester.enterText(find.byKey(const Key('wse-reason')), 'moved');
    await tester.tap(find.byKey(const Key('wse-save')));
    await tester.pumpAndSettle();
    expect(api.edits.single['pieces'], isNull);
    expect(api.edits.single['piecesCount'], isNull);
  });

  testWidgets('the change history shows who, when, old → new and the reason', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseChangeHistory(
              changes: [change(1, 1, 'WHERE_STORED', 'Rack 3', 'Area B, Rack 7')], api: FakeApi())),
    ));
    expect(find.text('Changed'), findsOneWidget);
    expect(find.textContaining('Edi'), findsOneWidget);
    expect(find.textContaining('Rack 3 → Area B, Rack 7', findRichText: true), findsOneWidget);
    expect(find.text('Reason: moved for space'), findsOneWidget);
  });
}
