import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_detail_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_list.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_out_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `GET /api/warehouse-stock/{id}` after a part out and an undone out (field names of `Item` and `Out`).
const detailAnswer = {
  'IsSuccess': true,
  'StatusCode': 200,
  'Message': 'Stored cargo',
  'Data1': {
    'id': 1,
    'runningNo': 'WR-2026-0001',
    'saleOrderId': 23312,
    'jobNo': 'MY002601808',
    'customerName': 'WAN HAI LINES (M) SDN BHD',
    'jobType': 'SHIP SPARE',
    'portName': 'NORTHPORT',
    'berth': 'NORTHPORT- B10',
    'fromShip': 'WH358',
    'forShip': 'WH375',
    'jobQuantity': '5 PKG',
    'weight': '45 KG',
    'pieces': '5 PKG',
    'whereStored': 'Rack 3',
    'hasPhoto': false,
    'dateIn': '2026-11-16',
    'createdBy': 'ali',
    'inCharge': 'PUVIYARASU',
    'stockInBy': 'Ali Hassan',
    'awbNo': '176-12345675',
    'qrText': 'MALEVA STOCK WR-2026-0001',
    'status': 'PART_OUT',
    'piecesTotal': 5,
    'piecesLeft': 2,
    'outs': [
      {
        'id': 12,
        'outAt': '2026-11-17T14:30:00',
        'pieces': 3,
        'reason': 'LOADED_SHIP',
        'shipOrTruck': 'WH375',
        'note': 'crane 2',
        'hasPhoto': true,
        'byName': 'ali',
        'undone': false,
        'undoneAt': null,
        'undoReason': null,
        'canUndo': true,
      },
      {
        'id': 11,
        'outAt': '2026-11-17T09:00:00',
        'pieces': 1,
        'reason': 'DELIVERED_TRUCK',
        'shipOrTruck': 'WXY 1234',
        'note': null,
        'hasPhoto': false,
        'byName': 'siti',
        'undone': true,
        'undoneAt': '2026-11-17T09:10:00',
        'undoReason': 'wrong item',
        'canUndo': false,
      },
    ],
  },
};

WarehouseStockItem detailItem() => WarehouseStockItem.fromJava(JsonRead.map(JavaResponse.data(detailAnswer)));

/// The same item with the outs' canUndo set to [canUndo].
WarehouseStockItem withCanUndo(bool canUndo) {
  final data = Map<String, dynamic>.from(detailAnswer['Data1']! as Map);
  data['outs'] = [
    for (final o in data['outs'] as List) {...Map<String, dynamic>.from(o as Map), 'canUndo': canUndo && o['id'] == 12}
  ];
  return WarehouseStockItem.fromJava(data);
}

class FakeApi extends WarehouseStockApi {
  FakeApi({WarehouseStockItem? item})
      : _item = item,
        super(Dio(), companyId: () => 1);

  @override
  Future<List<WarehouseStockChange>> changes(int id) async => const [];

  WarehouseStockItem? _item;
  final lists = <WarehouseStockFilter>[];
  final outs = <(int, Map<String, String>, String?)>[];
  final undos = <(int, String)>[];
  Object? outError;

  @override
  Future<List<WarehouseStockItem>> list(
      {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async {
    lists.add(status);
    return [detailItem()];
  }

  @override
  Future<WarehouseStockItem> get(int id) async => _item ?? detailItem();

  List<WarehouseReleaseOrder> releases = const [];

  @override
  Future<List<WarehouseReleaseOrder>> releaseOrdersOf(int id) async => releases;

  @override
  Future<List<WarehousePlace>> places() async => const [
        WarehousePlace(id: 12, name: 'PASIR GUDANG', spellings: ['PGU']),
        WarehousePlace(id: 13, name: 'SHAH ALAM'),
      ];

  @override
  Future<WarehouseStockResult> stockOut(int id,
      {required Map<String, String> fields, File? photo, Uint8List? signature}) async {
    if (outError != null) throw outError!;
    outs.add((id, fields, photo?.path));
    return WarehouseStockResult(detailItem(), 'Stock out saved. WR-2026-0001: 2 of 5 left.');
  }

  @override
  Future<WarehouseStockResult> undoOut(int outId, String reason) async {
    undos.add((outId, reason));
    _item = withCanUndo(false);
    return WarehouseStockResult(_item!, 'Stock out undone. WR-2026-0001: 5 of 5 left.');
  }

  @override
  Future<Uint8List> photo(int id) => Future.error(const ApiFailure('No picture'));

  @override
  Future<Uint8List> qr(int id) => Future.error(const ApiFailure('No picture'));

  @override
  Future<Uint8List> outPhoto(int outId) => Future.error(const ApiFailure('No picture'));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'ali', 'role_id': 700});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
  });

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('an item with outs and canUndo is read as Java sends it', () {
    final item = detailItem();
    expect(item.status, warehouseStatusPartOut);
    expect(item.piecesTotal, 5);
    expect(item.piecesLeft, 2);
    expect(warehouseStatusText(item), 'Part out · 2 of 5 left');
    expect(item.outs, hasLength(2));
    final latest = item.outs.first;
    expect(latest.id, 12);
    expect(latest.pieces, 3);
    expect(warehouseReasonLabel(latest.reason), 'Loaded on ship');
    expect(latest.hasPhoto, isTrue);
    expect(latest.canUndo, isTrue);
    expect(latest.undoneAt, '');
    final undone = item.outs.last;
    expect(undone.undone, isTrue);
    expect(undone.undoReason, 'wrong item');
    expect(undone.canUndo, isFalse);
    expect(warehouseTimeText(undone.undoneAt), '2026-11-17 09:10');
  });

  test('a list row has no outs; status words for IN and OUT', () {
    final data = Map<String, dynamic>.from(detailAnswer['Data1']! as Map)
      ..remove('outs')
      ..['status'] = 'OUT'
      ..['piecesLeft'] = 0;
    final out = WarehouseStockItem.fromJava(data);
    expect(out.outs, isEmpty);
    expect(warehouseStatusText(out), 'Out');
    expect(warehouseCanStockOut(out), isFalse);
    final inStore = WarehouseStockItem.fromJava({...data, 'status': 'IN', 'piecesLeft': 5});
    expect(warehouseStatusText(inStore), 'In store');
    expect(warehouseCanStockOut(inStore), isTrue);
  });

  test('the filter is sent as status', () {
    expect(warehouseListQuery(), {'status': 'IN_STORE'});
    expect(warehouseListQuery(q: ' rack ', status: WarehouseStockFilter.partOut), {'q': 'rack', 'status': 'PART_OUT'});
    expect(warehouseListQuery(status: WarehouseStockFilter.out)['status'], 'OUT');
    expect(warehouseListQuery(status: WarehouseStockFilter.all)['status'], 'ALL');
  });

  testWidgets('tapping a filter reads the list again with that status', (tester) async {
    tall(tester);
    final api = FakeApi();
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: WarehouseStockList(api: api, onOpen: (_) {}, onStockOut: (_) {}))));
    await tester.pump();
    expect(api.lists, [WarehouseStockFilter.inStore]);
    expect(find.text('Part out · 2 of 5 left'), findsOneWidget);
    expect(find.byKey(const Key('ws-row-out-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ws-filter-OUT')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ws-filter-ALL')));
    await tester.pump();
    expect(api.lists, [WarehouseStockFilter.inStore, WarehouseStockFilter.out, WarehouseStockFilter.all]);
  });

  test('part pieces must be 1 to the pieces left; a reason is needed', () {
    final item = detailItem(); // 2 of 5 left
    String? check(bool part, String pieces, [String? reason = 'LOADED_SHIP']) =>
        warehouseStockOutProblem(item: item, part: part, pieces: pieces, reason: reason, hasPhoto: true);
    expect(check(false, ''), isNull);
    expect(check(true, '2'), isNull);
    expect(check(true, '1'), isNull);
    expect(check(true, ''), warehouseBadPieces);
    expect(check(true, '0'), warehouseBadPieces);
    expect(check(true, '1.5'), warehouseBadPieces);
    expect(check(true, '-1'), warehouseBadPieces);
    expect(check(true, '3'), 'Only 2 of 5 pieces are left. You cannot take out 3.');
    expect(check(false, '', null), warehousePickReason);
    expect(warehouseStockOutProblem(item: item, part: false, pieces: '', reason: 'LOADED_SHIP', hasPhoto: false),
        warehouseOutPhotoRequired);
    final out = WarehouseStockItem.fromJava(
        {...detailAnswer['Data1']! as Map<String, dynamic>, 'status': 'OUT', 'piecesLeft': 0});
    expect(warehouseStockOutProblem(item: out, part: false, pieces: '', reason: 'DISPOSED', hasPhoto: true),
        'WR-2026-0001 is already out. Nothing is left to take out.');
  });

  test('the stock-in number of pieces is a whole number 1 to 100000, or empty', () {
    expect(warehousePiecesCountProblem(''), isNull);
    expect(warehousePiecesCountProblem('5'), isNull);
    expect(warehousePiecesCountProblem('100000'), isNull);
    expect(warehousePiecesCountProblem('0'), warehouseBadPiecesCount);
    expect(warehousePiecesCountProblem('100001'), warehouseBadPiecesCount);
    expect(warehousePiecesCountProblem('2.5'), warehouseBadPiecesCount);
    expect(warehousePiecesFromText('1 pallet / 3 boxes'), 1);
    expect(warehousePiecesFromText('2 PKG'), 2);
    expect(warehousePiecesFromText('boxes'), 1);
  });

  test('the ws1-02 answer gets a plain message; the out rules are shown as sent', () {
    const sql =
        ApiFailure('Stock out is not set up yet: run db/warehouse/ws1-02-stock-out.sql first.', statusCode: 400);
    expect(warehouseStockSetupOf(sql), WarehouseStockSetup.outSqlNotRun);
    expect(warehouseStockErrorText(sql),
        'Stock out is not set up on the server yet. The SQL ws1-02 must be run first (db/warehouse/ws1-02-stock-out.sql).');
    const ws1 = ApiFailure('Warehouse Stock In is not set up yet: run db/warehouse/ws1-01-warehouse-stock.sql first.');
    expect(warehouseStockSetupOf(ws1), WarehouseStockSetup.sqlNotRun);
    const locked = ApiFailure('A stock out can be undone only on the day it was done (2026-11-16). It is locked now.');
    expect(warehouseStockErrorText(locked), locked.toString());
  });

  test('the Malaysia time is sent as the server reads it', () {
    expect(warehouseOutAtText(DateTime(2026, 11, 7, 4, 5)), '2026-11-07T04:05');
    expect(warehouseMalaysiaNow(DateTime.utc(2026, 11, 17, 20, 30)), DateTime(2026, 11, 18, 4, 30));
    expect(WarehouseStockApi.outFields(reason: 'DISPOSED'),
        {'pieces': '', 'reason': 'DISPOSED', 'shipOrTruck': '', 'outAt': '', 'note': ''});
  });

  testWidgets('the label shows job no, offload and loading vessel big, no "For ship" (owner 2026-11-26)',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(MaterialApp(home: WarehouseStockDetailPage(id: 1, api: FakeApi(item: withCanUndo(false)))));
    await tester.pump();
    await tester.pump();
    expect(find.descendant(of: find.byKey(const Key('ws-label-job')), matching: find.text('MY002601808')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ws-label-offload')), matching: find.text('WH358')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ws-label-loading')), matching: find.text('WH375')),
        findsOneWidget);
    expect(find.textContaining('For ship'), findsNothing);
    expect(find.text('In charge (CS): PUVIYARASU'), findsOneWidget);
    expect(find.text('Stock in by: Ali Hassan'), findsOneWidget);
    expect(find.text('AWB no: 176-12345675'), findsOneWidget);
    expect(find.text('BL no: -'), findsOneWidget);
  });

  testWidgets('Undo shows only on the out the server marks canUndo', (tester) async {
    tall(tester);
    await tester.pumpWidget(MaterialApp(home: WarehouseStockDetailPage(id: 1, api: FakeApi(item: withCanUndo(false)))));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('ws-out-12')), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.byKey(const ValueKey('ws-out-undone-11')), findsOneWidget);
    expect(find.text('Undone 2026-11-17 09:10: wrong item'), findsOneWidget);
    expect(find.text('2 of 5 pieces left'), findsOneWidget);
    expect(find.byKey(const Key('ws-detail-out')), findsOneWidget);

    await tester.pumpWidget(
        MaterialApp(home: WarehouseStockDetailPage(key: UniqueKey(), id: 1, api: FakeApi(item: withCanUndo(true)))));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('ws-undo-12')), findsOneWidget);
    expect(find.byKey(const ValueKey('ws-undo-11')), findsNothing);
  });

  testWidgets('Undo asks why and does not go through without a reason', (tester) async {
    tall(tester);
    final api = FakeApi(item: withCanUndo(true));
    var changed = 0;
    await tester.pumpWidget(MaterialApp(home: WarehouseStockDetailPage(id: 1, api: api, onChanged: () => changed++)));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ws-undo-12')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ws-undo-confirm')));
    await tester.pump();
    expect(find.text(warehouseUndoReasonNeeded), findsOneWidget);
    expect(api.undos, isEmpty);

    await tester.enterText(find.byKey(const Key('ws-undo-reason')), 'wrong item');
    await tester.tap(find.byKey(const Key('ws-undo-confirm')));
    await tester.pumpAndSettle();
    expect(api.undos, [(12, 'wrong item')]);
    expect(changed, 1);
    expect(find.text('Stock out undone. WR-2026-0001: 5 of 5 left.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ws-undo-12')), findsNothing);
  });

  testWidgets('the stock-out form checks, then sends the right fields', (tester) async {
    tall(tester);
    final api = FakeApi();
    WarehouseStockResult? result;
    File? next;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result =
                await openWarehouseStockOut(context, item: detailItem(), api: api, pickPhoto: (_) async => next),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // the loading ship is filled in; the time is now (sent empty)
    expect(tester.widget<TextField>(find.byKey(const Key('wso-ship'))).controller!.text, 'WH375');
    expect(find.text('Now'), findsOneWidget);

    // no reason yet: refused on the phone
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(find.text(warehousePickReason), findsOneWidget);
    expect(api.outs, isEmpty);

    // Part, too many
    await tester.tap(find.text('Part'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('wso-pieces')), '3');
    await tester.tap(find.byKey(const Key('wso-reason')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delivered by truck').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(find.text('Only 2 of 5 pieces are left. You cannot take out 3.'), findsOneWidget);
    expect(api.outs, isEmpty);

    await tester.enterText(find.byKey(const Key('wso-pieces')), '2');
    await tester.enterText(find.byKey(const Key('wso-ship')), 'WXY 1234');
    await tester.enterText(find.byKey(const Key('wso-note')), 'gate 3');
    // by truck: where it was delivered is needed (owner 2026-11-17), picked from the place list
    expect(find.text('Truck number'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(find.text(warehousePickPlace), findsOneWidget);
    expect(api.outs, isEmpty);
    await tester.ensureVisible(find.byKey(const Key('wso-place')));
    await tester.tap(find.byKey(const Key('wso-place')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('wso-place-search')), 'pgu');
    await tester.pump();
    expect(find.text('SHAH ALAM'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('wso-place-12')));
    await tester.pumpAndSettle();
    expect(find.text('PASIR GUDANG'), findsOneWidget);
    // no photo yet: refused on the phone (owner 2026-11-17: photo required, like stock in)
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(find.text(warehouseOutPhotoRequired), findsOneWidget);
    expect(api.outs, isEmpty);

    next = File('out.jpg');
    await tester.tap(find.byKey(const Key('wso-take-photo')));
    await tester.pump();
    // by truck: who collected it goes on the Delivery Note (ws1-10, as the web)
    await tester.ensureVisible(find.byKey(const Key('wso-save')));
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(find.text(warehouseCollectorNeeded), findsOneWidget);
    expect(api.outs, isEmpty);
    await tester.ensureVisible(find.byKey(const Key('wso-collector')));
    await tester.enterText(find.byKey(const Key('wso-collector')), 'Ahmad bin Ali');
    await tester.enterText(find.byKey(const Key('wso-company')), 'ABC Transport');
    await tester.ensureVisible(find.byKey(const Key('wso-save')));
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pumpAndSettle();
    expect(api.outs.single.$1, 1);
    expect(api.outs.single.$2, {
      'pieces': '2',
      'reason': 'DELIVERED_TRUCK',
      'shipOrTruck': 'WXY 1234',
      'outAt': '',
      'note': 'gate 3',
      'placeId': '12',
      'collectorName': 'Ahmad bin Ali',
      'collectorCompany': 'ABC Transport',
    });
    expect(api.outs.single.$3, 'out.jpg');
    expect(result?.message, 'Stock out saved. WR-2026-0001: 2 of 5 left.');
  });

  testWidgets('All sends empty pieces; a server refusal is shown in plain words', (tester) async {
    tall(tester);
    final api = FakeApi()
      ..outError = const ApiFailure('Stock out is not set up yet: run db/warehouse/ws1-02-stock-out.sql first.');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    WarehouseStockOutPage(item: detailItem(), api: api, pickPhoto: (_) async => File('all.jpg')))),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wso-reason')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loaded on ship').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wso-take-photo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('The SQL ws1-02 must be run first'), findsOneWidget);

    api.outError = null;
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pump();
    expect(api.outs.single.$2['pieces'], '');
    expect(api.outs.single.$2['reason'], 'LOADED_SHIP');
    expect(api.outs.single.$2['shipOrTruck'], 'WH375');
    expect(api.outs.single.$3, 'all.jpg');
  });

  testWidgets('a release order from CS fills the pieces and who collects, and goes with the out (ws1-10)',
      (tester) async {
    tall(tester);
    final api = FakeApi()
      ..releases = [
        WarehouseReleaseOrder.fromJava(
            {'id': 12, 'pieces': 1, 'status': 'READY', 'collectBy': 'ABC Transport', 'vehicleNo': 'WXY 1234'}),
        WarehouseReleaseOrder.fromJava({'id': 13, 'pieces': 1, 'status': 'DONE'}),
      ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockOutPage(item: detailItem(), api: api, pickPhoto: (_) async => File('ro.jpg'))),
    ));
    await tester.pumpAndSettle();
    // only open / ready orders are offered
    await tester.tap(find.byKey(const Key('wso-release')));
    await tester.pumpAndSettle();
    expect(find.textContaining('RO-13'), findsNothing);
    await tester.tap(find.textContaining('RO-12').last);
    await tester.pumpAndSettle();
    // 1 of the 2 left: a part out of 1
    expect(tester.widget<TextField>(find.byKey(const Key('wso-pieces'))).controller!.text, '1');
    expect(tester.widget<TextField>(find.byKey(const Key('wso-ship'))).controller!.text, 'WXY 1234');

    await tester.tap(find.byKey(const Key('wso-reason')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Returned to customer').last);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('wso-company'))).controller!.text, 'ABC Transport');
    await tester.enterText(find.byKey(const Key('wso-collector')), 'Ahmad');
    expect(find.text('Sign here'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('wso-take-photo')));
    await tester.tap(find.byKey(const Key('wso-take-photo')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('wso-save')));
    await tester.tap(find.byKey(const Key('wso-save')));
    await tester.pumpAndSettle();
    final sent = api.outs.single.$2;
    expect(sent['releaseOrderId'], '12');
    expect(sent['pieces'], '1');
    expect(sent['reason'], 'RETURNED');
    expect(sent['collectorName'], 'Ahmad');
    expect(sent['collectorCompany'], 'ABC Transport');
  });
}
