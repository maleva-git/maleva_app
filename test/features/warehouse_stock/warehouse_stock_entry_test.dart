import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// The app's Stock In / Stock Out = the web's (owner 2026-12-09): the same checks as the web's `draftProblem`, the same
/// fields to the shared Java API, and the Java answers read as they are.
void main() {
  const today = '2026-12-09';
  const now = '10:30';
  String? problem(WarehouseStockInDraft d, {bool photo = true}) =>
      warehouseStockInProblem(d, hasPhoto: photo, today: today, nowTime: now);
  const ok = WarehouseStockInDraft(saleOrderId: 23312, port: 'NORTHPORT- B10', whereStored: 'Rack 3');

  test('a job, or No job yet with the pieces and one clue for Customer Service', () {
    expect(problem(ok), isNull);
    expect(problem(const WarehouseStockInDraft(port: 'X', whereStored: 'R')), contains('No job yet'));
    const noJob = WarehouseStockInDraft(noJob: true, port: 'NORTHPORT- B10', whereStored: 'Rack 3');
    expect(problem(noJob), contains('number of pieces'));
    expect(problem(const WarehouseStockInDraft(noJob: true, port: 'P', whereStored: 'R', piecesCount: '3')),
        warehouseNoJobClue);
    expect(problem(const WarehouseStockInDraft(
            noJob: true, port: 'P', whereStored: 'R', piecesCount: '3', cargoMarks: 'Master MV SAMPLE STAR')),
        isNull);
  });

  test('how it came, what arrived and when are checked like the web', () {
    WarehouseStockInDraft d({
      String arrivedBy = '',
      String courier = '',
      String truckNo = '',
      String condition = 'GOOD',
      String damageNote = '',
      String weightKg = '',
      String pieces = '',
      String dateIn = '',
      String dateInReason = '',
      String receivedTime = '',
    }) =>
        WarehouseStockInDraft(
          saleOrderId: 1,
          port: 'P',
          whereStored: 'R',
          arrivedBy: arrivedBy,
          courier: courier,
          truckNo: truckNo,
          condition: condition,
          damageNote: damageNote,
          weightKg: weightKg,
          pieces: pieces,
          dateIn: dateIn,
          dateInReason: dateInReason,
          receivedTime: receivedTime,
        );
    expect(problem(d(arrivedBy: 'COURIER')), contains('which courier'));
    expect(problem(d(arrivedBy: 'COURIER', courier: 'DHL')), isNull);
    expect(problem(d(arrivedBy: 'OUR_TRUCK')), contains('truck number'));
    expect(problem(d(arrivedBy: 'OUTSIDE_TRUCK', truckNo: 'WXY 1234')), isNull);
    expect(problem(d(condition: 'WET')), 'Write what is wrong with the cargo (wet).');
    expect(problem(d(weightKg: 'abc')), 'Weight (kg) must be a number.');
    expect(problem(d(weightKg: '1,350.5')), isNull);
    expect(problem(d(pieces: '350 KG')), contains('looks like a weight'));
    expect(problem(d(receivedTime: '11:00')), 'Time received cannot be later than now.');
    expect(problem(d(receivedTime: '11:00', dateIn: '2026-12-08', dateInReason: 'old cargo')), isNull);
    expect(problem(d(dateIn: '2026-12-08')), 'Type why the cargo came in earlier than today.');
    expect(problem(d(dateIn: '2026-12-10')), 'Date in cannot be in the future.');
    expect(problem(ok, photo: false), 'Take a photo of the cargo.');
  });

  test('the form sends the web field names; what does not apply is left out', () {
    const d = WarehouseStockInDraft(
      saleOrderId: 23312,
      port: 'NORTHPORT- B10',
      whereStored: 'R1-A-2 · Rack 1',
      locationId: 7,
      cargoType: 'DG',
      arrivedBy: 'COURIER',
      courier: 'DHL',
      trackingNo: '176-123',
      truckNo: 'not for a courier',
      condition: 'DAMAGED',
      damageNote: '1 carton crushed',
      weightKg: '1,350',
      deliveredBy: 'Ali',
      cargoMarks: 'only for no job',
    );
    expect(d.fields, {
      'saleOrderId': '23312',
      'whereStored': 'R1-A-2 · Rack 1',
      'port': 'NORTHPORT- B10',
      'locationId': '7',
      'cargoType': 'DG',
      'weightKg': '1350',
      'condition': 'DAMAGED',
      'damageNote': '1 carton crushed',
      'arrivedBy': 'COURIER',
      'courier': 'DHL',
      'trackingNo': '176-123',
      'deliveredBy': 'Ali',
    });
    const noJob = WarehouseStockInDraft(
        saleOrderId: 5, noJob: true, port: 'P', whereStored: 'R', piecesCount: '3', cargoMarks: 'MV STAR');
    expect(noJob.fields['noJob'], 'true');
    expect(noJob.fields.containsKey('saleOrderId'), isFalse);
    expect(noJob.fields['cargoMarks'], 'MV STAR');
    // GENERAL with no place is not sent, so a server before ws1-10 keeps the old save
    expect(ok.fields.containsKey('cargoType'), isFalse);
  });

  test('the receipt, the no-job clues and a no-job WR are read from the Java answer', () {
    final item = WarehouseStockItem.fromJava({
      'id': 9,
      'runningNo': 'WR-2026-0015',
      'saleOrderId': 0,
      'jobNo': null,
      'receipt': {
        'packageType': 'PALLET',
        'weightKg': 350.5,
        'condition': 'WET',
        'damageNote': 'wet at the bottom',
        'arrivedBy': 'OUR_TRUCK',
        'truckNo': 'VR 7151',
        'deliveredBy': 'Ali',
        'hasSignature': true,
        'receivedAt': '2026-12-09T10:15',
      },
      'cargo': {'trackingNo': '176-12345675', 'shipper': 'Sample Marine'},
    });
    expect(item.noJob, isTrue);
    expect(item.jobNoText, 'NO JOB YET');
    expect(warehouseCanStockOut(item), isFalse, reason: 'no job yet cannot go out');
    expect(item.receipt!.cameRows, [
      ('Came by', 'Our truck'),
      ('Truck', 'VR 7151'),
      ('Handed over by', 'Ali'),
      ('Signature', 'Signed'),
      ('Received at', '2026-12-09 10:15'),
    ]);
    expect(item.receipt!.arrivedRows.first, ('Package', 'Pallet'));
    expect(item.receipt!.arrivedRows, contains(('Weight', '350.5 kg')));
    expect(item.cargo!.trackingNo, '176-12345675');
    final withJob = WarehouseStockItem.fromJava({'id': 1, 'jobNo': 'MY1', 'piecesLeft': 2, 'piecesTotal': 2});
    expect(withJob.noJob, isFalse, reason: 'an older answer without saleOrderId still has its job');
    expect(withJob.receipt, isNull);
  });

  test('storage places of the chosen port, HOLD last; release orders and load lines', () {
    final places = [
      WarehouseStoragePlace.fromJava({'id': 1, 'berth': 'WESTPORT- B13', 'code': 'HOLD', 'kind': 'HOLD'}),
      WarehouseStoragePlace.fromJava({'id': 2, 'berth': 'WESTPORT- B18', 'code': 'R2', 'name': 'Rack 2'}),
      WarehouseStoragePlace.fromJava({'id': 3, 'berth': 'NORTHPORT- B10', 'code': 'R1'}),
      WarehouseStoragePlace.fromJava({'id': 4, 'berth': 'WESTPORT- B13', 'code': 'R0', 'active': false}),
    ];
    expect(warehousePlacesForPort(places, 'WESTPORT- B13').map((p) => p.code), ['R2', 'HOLD']);
    expect(warehousePlacesForPort(places, ''), isEmpty);
    expect(places[1].text, 'R2 · Rack 2');
    expect(places[2].text, 'R1');

    final ro = WarehouseReleaseOrder.fromJava(
        {'id': 12, 'pieces': 3, 'status': 'READY', 'collectBy': 'ABC Sdn Bhd', 'plannedAt': '2026-12-09T10:30:00'});
    expect(ro.isOpen, isTrue);
    expect(ro.text, 'RO-12 · 3 pieces · ABC Sdn Bhd · 2026-12-09 10:30 · ready');
    expect(WarehouseReleaseOrder.fromJava({'id': 1, 'status': 'DONE'}).isOpen, isFalse);

    expect(warehouseExpectedText(null, 3), isNull);
    expect(warehouseExpectedText(4, 4), 'Matches the job: 4 expected.');
    expect(warehouseExpectedText(4, 3), "SHORT: 1 less than the job's 4.");
    expect(warehouseShortOrOver('5 PKG', 3), (expected: 5, diff: -2));
    expect(warehouseShortOrOver('PKG', 3), isNull);
  });

  test('stock out: the collector and the release order go with the out (ws1-10)', () {
    expect(warehouseNeedsCollector('DELIVERED_TRUCK'), isTrue);
    expect(warehouseNeedsCollector('RETURNED'), isTrue);
    expect(warehouseNeedsCollector('LOADED_SHIP'), isFalse);
    final byTruck = WarehouseStockApi.outFields(
        reason: 'DELIVERED_TRUCK', collectorName: ' Ahmad ', collectorIc: '900101-01-1234', releaseOrderId: 12);
    expect(byTruck['collectorName'], 'Ahmad');
    expect(byTruck['collectorIc'], '900101-01-1234');
    expect(byTruck['releaseOrderId'], '12');
    final ship = WarehouseStockApi.outFields(reason: 'LOADED_SHIP', collectorName: 'Ahmad');
    expect(ship.containsKey('collectorName'), isFalse, reason: 'loaded on ship has no collector');
  });
}
