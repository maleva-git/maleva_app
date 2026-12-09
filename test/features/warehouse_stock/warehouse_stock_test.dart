import 'dart:typed_data';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_form.dart';

/// `GET /api/warehouse-stock/jobs?q=MY0026` as the Java API sends it (field names of `JobOption`).
const jobsAnswer = {
  'IsSuccess': true,
  'StatusCode': 200,
  'Message': 'Jobs',
  'Data1': [
    {
      'saleOrderId': 23312,
      'jobNo': 'MY002601808',
      'customerName': 'WAN HAI LINES (M) SDN BHD',
      'jobType': 'SHIP SPARE',
      'portName': 'NORTHPORT',
      'berth': 'NORTHPORT- B10',
      'fromShip': 'WH358',
      'forShip': 'WH375',
      'quantity': '2 PKG',
      'weight': '45 KG',
    }
  ],
};

/// `POST /api/warehouse-stock` answer (field names of `Item`).
const savedAnswer = {
  'IsSuccess': true,
  'StatusCode': 200,
  'Message': 'Saved WR-2026-0001 for MY002601808.',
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
    'forShip': null,
    'jobQuantity': '2 PKG',
    'weight': '45 KG',
    'pieces': '2 PKG',
    'whereStored': 'Westport warehouse, Area B, Rack 3',
    'hasPhoto': true,
    'dateIn': '2026-11-17',
    'createdBy': 'ali',
    'qrText': 'MALEVA STOCK WR-2026-0001\nPort: NORTHPORT',
  },
};

class FakeApi extends WarehouseStockApi {
  FakeApi() : super(Dio(), companyId: () => 1);

  @override
  Future<List<WarehouseStockChange>> changes(int id) async => const [];

  final saves = <Map<String, Object?>>[];

  /// The rest of the web form sent with each save, and whether a signature went with it.
  final extras = <(Map<String, String>, bool)>[];
  final movedToWarehouse = <int>[];
  WarehouseJobStatus status =
      const WarehouseJobStatus(statusName: 'ASSIGNED', atWarehouse: false, suggest: true, canChange: true);

  @override
  Future<WarehouseJobStatus> jobStatus(int saleOrderId) async => status;

  @override
  Future<List<String>> ports() async => const ['NORTHPORT- B10', 'PTP-J33'];

  List<WarehouseStoragePlace> storeSpots = const [];
  List<WarehouseStockItem> sameJob = const [];

  @override
  Future<List<WarehouseStoragePlace>> storagePlaces() async => storeSpots;

  @override
  Future<List<String>> trucks() async => const ['VR 7151', 'WXY 1234'];

  @override
  Future<double?> expectedPieces(int saleOrderId) async => null;

  @override
  Future<List<WarehouseStockItem>> byJob(int saleOrderId) async => sameJob;

  @override
  Future<List<WarehouseJob>> jobs(String q) async =>
      JsonRead.listOfMaps(JavaResponse.data(jobsAnswer)).map(WarehouseJob.fromJava).toList();

  @override
  Future<List<WarehouseStockItem>> list(
          {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async =>
      const [];

  @override
  Future<WarehouseStockItem> save(
      {required int saleOrderId,
      required String whereStored,
      String? pieces,
      String? piecesCount,
      String? port,
      bool atWarehouse = false,
      required File photo,
      List<File> extraPhotos = const [],
      Map<String, String> more = const {},
      Uint8List? signature}) async {
    if (atWarehouse) movedToWarehouse.add(saleOrderId);
    extras.add((more, signature != null));
    saves.add({
      'saleOrderId': saleOrderId,
      'whereStored': whereStored,
      'pieces': pieces,
      'piecesCount': piecesCount,
      'port': port,
      'photo': photo.path,
      'extraPhotos': [for (final f in extraPhotos) f.path],
    });
    return WarehouseStockItem.fromJava(JsonRead.map(JavaResponse.data(savedAnswer)));
  }
}

void main() {
  test('the Java answers are read as they are', () {
    final job = WarehouseJob.fromJava(JsonRead.listOfMaps(JavaResponse.data(jobsAnswer)).single);
    expect(job.saleOrderId, 23312);
    expect(job.portName, 'NORTHPORT');
    expect(job.quantity, '2 PKG');
    expect(warehouseCargoText(job.quantity, job.weight), '2 PKG / 45 KG');

    final item = WarehouseStockItem.fromJava(JsonRead.map(JavaResponse.data(savedAnswer)));
    expect(item.runningNo, 'WR-2026-0001');
    expect(item.hasPhoto, isTrue);
    expect(item.forShip, '');
    expect(item.dateIn, '2026-11-17');
    expect(item.whereStored, 'Westport warehouse, Area B, Rack 3');
  });

  test('cargo text leaves out an empty part', () {
    expect(warehouseCargoText('', '45 KG'), '45 KG');
    expect(warehouseCargoText('3 boxes', ''), '3 boxes');
    expect(warehouseCargoText(' ', ' '), '');
  });

  test('no photo, no save', () {
    final job = WarehouseJob.fromJava(JsonRead.listOfMaps(JavaResponse.data(jobsAnswer)).single);
    const port = 'NORTHPORT- B10';
    expect(warehouseStockCanSave(job: job, port: port, whereStored: 'Rack 3', hasPhoto: false), isFalse);
    expect(warehouseStockCanSave(job: job, port: port, whereStored: '  ', hasPhoto: true), isFalse);
    expect(warehouseStockCanSave(job: null, port: port, whereStored: 'Rack 3', hasPhoto: true), isFalse);
    expect(warehouseStockCanSave(job: job, port: '', whereStored: 'Rack 3', hasPhoto: true), isFalse);
    expect(warehouseStockCanSave(job: job, port: port, whereStored: 'Rack 3', hasPhoto: true), isTrue);
    expect(warehouseStockMissing(job: job, port: port, whereStored: 'Rack 3', hasPhoto: false),
        'Take a photo of the cargo.');
    expect(warehouseStockMissing(job: job, port: '', whereStored: 'Rack 3', hasPhoto: true), warehousePickPort);
    expect(warehouseStockMissing(job: job, port: port, whereStored: 'Rack 3', hasPhoto: true), isNull);
  });

  test('the SQL-first and switched-off answers get a plain message; others are shown as sent', () {
    const sql = ApiFailure('Warehouse Stock In is not set up yet: run db/warehouse/ws1-01-warehouse-stock.sql first.',
        statusCode: 400);
    expect(warehouseStockSetupOf(sql), WarehouseStockSetup.sqlNotRun);
    expect(warehouseStockErrorText(sql), contains('ws1-01 must be run first'));
    expect(warehouseStockSetupOf(const ApiFailure('Warehouse Stock In is switched off (warehouse-stock.enabled).')),
        WarehouseStockSetup.switchedOff);
    const photo = ApiFailure('A photo of the cargo is required.', statusCode: 400);
    expect(warehouseStockErrorText(photo), 'A photo of the cargo is required.');
  });

  test('the roles the server allows, never a driver', () {
    for (final r in [100, 200, 300, 400, 500, 600, 700, 2000]) {
      expect(canOpenWarehouseStock(roleId: r, isDriver: false), isTrue, reason: '$r');
    }
    expect(canOpenWarehouseStock(roleId: 800, isDriver: false), isFalse);
    expect(canOpenWarehouseStock(roleId: 1000, isDriver: false), isFalse);
    expect(canOpenWarehouseStock(roleId: 500, isDriver: true), isFalse);
  });

  test('the photo is sent as an image', () {
    expect(warehousePhotoType('/tmp/a.jpg').toString(), 'image/jpeg');
    expect(warehousePhotoType('/tmp/a.PNG').toString(), 'image/png');
    expect(warehousePhotoType('/tmp/a').toString(), 'image/jpeg');
  });

  testWidgets('Save stays off until job, where stored and a photo are there', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    File? next;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WarehouseStockForm(api: api, onSaved: (_, {required showLabel}) {}, pickPhoto: (_) async => next),
      ),
    ));
    FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('ws-save')));
    expect(save().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('ws-job-search')), 'MY0026');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ws-job-23312')));
    await tester.pump();
    expect(find.text('WAN HAI LINES (M) SDN BHD'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('ws-pieces'))).controller!.text, '2 PKG');

    await tester.enterText(find.byKey(const Key('ws-where')), 'Westport warehouse, Area B, Rack 3');
    await tester.pump();
    expect(save().onPressed, isNull, reason: 'no photo yet');
    // the number of pieces: shown default from the pieces text; a bad number is refused before sending
    expect(find.text('Whole number, for stock out. Empty = 2'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ws-pieces-count')), '0');
    await tester.pump();
    expect(find.text(warehouseBadPiecesCount), findsWidgets);
    await tester.enterText(find.byKey(const Key('ws-pieces-count')), '2');
    await tester.pump();
    expect(find.text('Take a photo of the cargo.'), findsOneWidget);

    // the user cancels the camera: still no photo
    await tester.ensureVisible(find.byKey(const Key('ws-take-photo')));
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    expect(save().onPressed, isNull);

    next = File('cargo.jpg');
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    expect(find.byKey(const Key('ws-photo-preview')), findsOneWidget);
    expect(find.text('1 of 10 photos - the first is printed on the label.'), findsOneWidget);
    expect(save().onPressed, isNotNull);

    await tester.ensureVisible(find.byKey(const Key('ws-save')));
    await tester.tap(find.byKey(const Key('ws-save')));
    await tester.pump();
    await tester.pump();
    expect(api.saves.single, {
      'saleOrderId': 23312,
      'whereStored': 'Westport warehouse, Area B, Rack 3',
      'pieces': '2 PKG',
      'piecesCount': '2',
      'port': 'NORTHPORT- B10',
      'photo': 'cargo.jpg',
      'extraPhotos': <String>[],
    });
    expect(find.text('WR-2026-0001'), findsOneWidget);
    expect(find.text('Show label'), findsOneWidget);
  });

  test('Search takes the job whose number is exactly what was typed, else the only one found', () {
    WarehouseJob job(int id, String no) => WarehouseJob.fromJava({'saleOrderId': id, 'jobNo': no});
    final two = [job(1, 'MY002601808'), job(2, 'MY0026018080')];
    expect(warehouseJobToPick(two, ' my002601808 ')?.saleOrderId, 1);
    expect(warehouseJobToPick(two, 'MY00260180'), isNull, reason: 'a choice to make');
    expect(warehouseJobToPick([job(3, 'MY002601900')], 'MY0026019')?.saleOrderId, 3);
    expect(warehouseJobToPick(const [], 'MY0026019'), isNull);
  });

  testWidgets('typing the job number and Search picks the job (owner 2026-11-17)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: WarehouseStockForm(api: FakeApi(), onSaved: (_, {required showLabel}) {})),
    ));
    await tester.enterText(find.byKey(const Key('ws-job-search')), 'my002601808');
    await tester.tap(find.byKey(const Key('ws-job-search-go')));
    await tester.pump();
    await tester.pump();
    expect(find.text('WAN HAI LINES (M) SDN BHD'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('ws-pieces'))).controller!.text, '2 PKG');
  });

  testWidgets('the job from the warehouse home search is filled in and picked', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(api: FakeApi(), onSaved: (_, {required showLabel}) {}, initialJob: 'MY002601808')),
    ));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.text('WAN HAI LINES (M) SDN BHD'), findsOneWidget);
    expect(find.byKey(const Key('ws-job-search')), findsNothing,
        reason: 'picked: the search box is replaced by the job');
  });

  test('the job\'s own port is found in the port list; the label shows the short name', () {
    final job =
        WarehouseJob.fromJava({'saleOrderId': 1, 'jobNo': 'MY1', 'portName': 'NORTHPORT', 'berth': 'northport- b10'});
    expect(warehouseJobPortInList(job, const ['NORTHPORT- B10', 'PTP-J33']), 'NORTHPORT- B10');
    expect(warehouseJobPortInList(job, const ['PTP-J33']), '');
    expect(warehouseJobPortInList(null, const ['PTP-J33']), '');
    expect(warehousePortLabel('PTP-J33'), 'PTP');
    expect(warehousePortLabel('KERTEH'), 'KERTEH');
  });

  testWidgets('the port starts on the job\'s port and another port can be picked (owner 2026-11-17)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(
              api: api, onSaved: (_, {required showLabel}) {}, pickPhoto: (_) async => File('cargo.jpg'))),
    ));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('ws-job-search')), 'MY002601808');
    await tester.tap(find.byKey(const Key('ws-job-search-go')));
    await tester.pump();
    await tester.pump();
    expect(find.text('NORTHPORT- B10'), findsOneWidget);
    expect(find.text('The label shows NORTHPORT.'), findsOneWidget);

    await tester.tap(find.text('NORTHPORT- B10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PTP-J33').last);
    await tester.pumpAndSettle();
    expect(find.text('The label shows PTP.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('ws-where')), 'PTP cabin');
    await tester.ensureVisible(find.byKey(const Key('ws-take-photo')));
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ws-save')));
    await tester.tap(find.byKey(const Key('ws-save')));
    await tester.pump();
    await tester.pump();
    expect(api.saves.single['port'], 'PTP-J33');
  });

  test('the saved message keeps only the job status line', () {
    expect(warehouseStatusLine('Saved WR-2026-0001 for MY1. Job status changed to AT WAREHOUSE.'),
        'Job status changed to AT WAREHOUSE.');
    expect(warehouseStatusLine('Saved WR-2026-0001 for MY1. The job status was NOT changed: port charges pending'),
        'The job status was NOT changed: port charges pending');
    expect(warehouseStatusLine('Saved WR-2026-0001 for MY1.'), '');
  });

  test('AT WAREHOUSE is ticked by the suggestion unless the person chose', () {
    const later =
        WarehouseJobStatus(statusName: 'WAITING FOR BILLING', atWarehouse: false, suggest: false, canChange: true);
    const there = WarehouseJobStatus(statusName: 'AT WAREHOUSE', atWarehouse: true, suggest: false, canChange: false);
    const assigned = WarehouseJobStatus(statusName: 'ASSIGNED', atWarehouse: false, suggest: true, canChange: true);
    expect(warehouseMoveTicked(null, assigned), isTrue);
    expect(warehouseMoveTicked(false, assigned), isFalse);
    expect(warehouseMoveTicked(null, later), isFalse);
    expect(warehouseMoveTicked(true, later), isTrue);
    expect(warehouseMoveTicked(true, there), isFalse);
    expect(warehouseMoveTicked(null, null), isFalse);
  });

  testWidgets('picking the job shows its status and saves with AT WAREHOUSE ticked (owner 2026-11-17)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(
              api: api, onSaved: (_, {required showLabel}) {}, pickPhoto: (_) async => File('cargo.jpg'))),
    ));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('ws-job-search')), 'MY002601808');
    await tester.tap(find.byKey(const Key('ws-job-search-go')));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Job status: ASSIGNED', findRichText: true), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byKey(const Key('ws-at-warehouse'))).value, isTrue);

    await tester.enterText(find.byKey(const Key('ws-where')), 'Rack 1');
    await tester.ensureVisible(find.byKey(const Key('ws-take-photo')));
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ws-save')));
    await tester.tap(find.byKey(const Key('ws-save')));
    await tester.pump();
    await tester.pump();
    expect(api.movedToWarehouse, [23312]);
  });

  testWidgets('photo: Take photo uses the camera, Upload photo the gallery (owner 2026-11-17)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sources = <ImageSource>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(
              api: FakeApi(),
              onSaved: (_, {required showLabel}) {},
              pickPhoto: (source) async {
                sources.add(source);
                return null;
              })),
    ));
    await tester.pump();
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Upload photo'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ws-upload-photo')));
    await tester.tap(find.byKey(const Key('ws-upload-photo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    expect(sources, [ImageSource.gallery, ImageSource.camera]);
  });

  testWidgets('several photos: the first is the main one, the rest go as extra photos, x removes one (owner 2026-11-27)',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    var n = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(
              api: api,
              onSaved: (_, {required showLabel}) {},
              pickPhoto: (_) async => File('cam-${++n}.jpg'),
              pickPhotos: (limit) async => [File('g1.jpg'), File('g2.jpg'), File('g3.jpg')].take(limit).toList())),
    ));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ws-take-photo')));
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ws-upload-photo')));
    await tester.tap(find.byKey(const Key('ws-upload-photo')));
    await tester.pump();
    expect(find.text('4 of 10 photos - the first is printed on the label.'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ws-photo-remove-2')));
    await tester.pump();
    expect(find.text('3 of 10 photos - the first is printed on the label.'), findsOneWidget);
  });

  test('the WR reads its extra photo ids; a WR with none has an empty list', () {
    final item = WarehouseStockItem.fromJava({'id': 5, 'hasPhoto': true, 'photos': [7, 8]});
    expect(item.photos, [7, 8]);
    expect(item.photoCount, 3);
    expect(WarehouseStockItem.fromJava({'id': 6, 'hasPhoto': true}).photoCount, 1);
  });

  testWidgets('No job yet: no job picker, a clue and the number of pieces, then saved for CS (ws1-09)', (tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: WarehouseStockForm(
              api: api, onSaved: (_, {required showLabel}) {}, pickPhoto: (_) async => File('cargo.jpg'))),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ws-no-job')));
    await tester.pump();
    expect(find.byKey(const Key('ws-job-search')), findsNothing);
    expect(find.byKey(const Key('ws-no-job-box')), findsOneWidget);

    await tester.tap(find.text('Pick the port'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PTP-J33').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ws-where')), 'PTP cabin');
    await tester.pump();
    expect(find.text('Type the number of pieces (there is no job to take it from).'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ws-pieces-count')), '3');
    await tester.pump();
    expect(find.text(warehouseNoJobClue), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ws-marks')), 'Master MV SAMPLE STAR c/o Maleva');
    // came by courier: the courier must be picked
    await tester.tap(find.byKey(const Key('ws-arrived-COURIER')));
    await tester.pump();
    expect(find.byKey(const Key('ws-tracking-nj')), findsNothing, reason: 'the courier box asks the tracking no');
    await tester.ensureVisible(find.byKey(const Key('ws-take-photo')));
    await tester.tap(find.byKey(const Key('ws-take-photo')));
    await tester.pump();
    expect(find.text('Pick which courier brought it (DHL, FedEx …).'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ws-courier-DHL')));
    await tester.pump();
    // damaged needs a note
    await tester.tap(find.byKey(const Key('ws-condition-DAMAGED')));
    await tester.pump();
    expect(find.text('Write what is wrong with the cargo (damaged).'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ws-damage')), '1 carton crushed');
    await tester.pump();
    expect(find.byKey(const Key('ws-missing')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('ws-save')));
    await tester.tap(find.byKey(const Key('ws-save')));
    await tester.pump();
    await tester.pump();
    expect(api.saves.single['saleOrderId'], 0);
    expect(api.movedToWarehouse, isEmpty);
    final (more, signed) = api.extras.single;
    expect(more['noJob'], 'true');
    expect(more.containsKey('saleOrderId'), isFalse);
    expect(more['cargoMarks'], 'Master MV SAMPLE STAR c/o Maleva');
    expect(more['arrivedBy'], 'COURIER');
    expect(more['courier'], 'DHL');
    expect(more['condition'], 'DAMAGED');
    expect(more['damageNote'], '1 carton crushed');
    expect(signed, isFalse);
  });
}
