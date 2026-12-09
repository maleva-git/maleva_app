import 'package:maleva/core/utils/json_read.dart';

/// The warehouse entry as the web has it (owner 2026-12-09: "make the app the same"): no-job cargo (ws1-09), how it
/// came, what arrived, received by / date (ws1-08), storage place + cargo type, handover signature, and at stock out the
/// collector + signature + release order (ws1-10). Shapes as the shared Java `/api/warehouse-stock` answers them;
/// rules mirror the web's `draftProblem` and the server's checks (the server checks again).

/// How it came (Java `ArrivedBy`), in the web's order.
const List<(String, String)> warehouseArrivedBy = [
  ('OUR_TRUCK', 'Our truck'),
  ('OUTSIDE_TRUCK', 'Outside truck'),
  ('COURIER', 'Courier'),
  ('HAND_CARRY', 'Hand carry'),
  ('FROM_VESSEL', 'From a vessel'),
  ('OTHER', 'Other'),
];

/// Couriers (Java `WarehouseStockService.COURIERS`).
const List<(String, String)> warehouseCouriers = [
  ('DHL', 'DHL'),
  ('FEDEX', 'FedEx'),
  ('UPS', 'UPS'),
  ('TNT', 'TNT'),
  ('ARAMEX', 'Aramex'),
  ('CITYLINK', 'City-Link'),
  ('POSLAJU', 'Pos Laju'),
  ('OTHER', 'Other'),
];

const List<String> warehousePackageTypes = ['PALLET', 'CARTON', 'CRATE', 'DRUM', 'IBC', 'BUNDLE', 'LOOSE', 'OTHER'];

/// Condition codes and words; GOOD needs no note.
const List<(String, String)> warehouseConditions = [
  ('GOOD', 'Good'),
  ('DAMAGED', 'Damaged'),
  ('WET', 'Wet'),
  ('OPENED', 'Opened'),
  ('OTHER', 'Other'),
];

/// Cargo types (ws1-10), GENERAL first.
const List<(String, String)> warehouseCargoTypes = [
  ('GENERAL', 'General'),
  ('DG', 'Dangerous goods (DG)'),
  ('COLD', 'Cold / chilled'),
  ('VALUABLE', 'Valuable'),
  ('OVERSIZE', 'Oversize'),
  ('FRAGILE', 'Fragile'),
];

String _label(List<(String, String)> list, String code) =>
    list.where((e) => e.$1 == code).map((e) => e.$2).firstOrNull ?? code;

String warehouseArrivedByLabel(String code) => _label(warehouseArrivedBy, code);
String warehouseCourierLabel(String code) => _label(warehouseCouriers, code);
String warehouseConditionLabel(String code) => _label(warehouseConditions, code);
String warehouseCargoTypeLabel(String code) => _label(warehouseCargoTypes, code);

/// "PALLET" → "Pallet".
String warehousePackageLabel(String code) =>
    code.isEmpty ? code : code[0].toUpperCase() + code.substring(1).toLowerCase();

/// What was typed for the receiving note (Java `WarehouseStockService.Receipt`); only in the detail.
class WarehouseReceipt {
  const WarehouseReceipt({
    this.packageType = '',
    this.weightKg = '',
    this.cbm = '',
    this.dimensions = '',
    this.condition = '',
    this.damageNote = '',
    this.arrivedBy = '',
    this.truckNo = '',
    this.driver = '',
    this.receivedBy = '',
    this.receivedAt = '',
    this.courier = '',
    this.trackingNo = '',
    this.shipper = '',
    this.deliveredBy = '',
    this.hasSignature = false,
  });

  static WarehouseReceipt? fromJava(dynamic value) {
    if (value is! Map) return null;
    final m = JsonRead.map(value);
    return WarehouseReceipt(
      packageType: JsonRead.string(m['packageType']),
      weightKg: JsonRead.string(m['weightKg']),
      cbm: JsonRead.string(m['cbm']),
      dimensions: JsonRead.string(m['dimensions']),
      condition: JsonRead.string(m['condition']),
      damageNote: JsonRead.string(m['damageNote']),
      arrivedBy: JsonRead.string(m['arrivedBy']),
      truckNo: JsonRead.string(m['truckNo']),
      driver: JsonRead.string(m['driver']),
      receivedBy: JsonRead.string(m['receivedBy']),
      receivedAt: JsonRead.string(m['receivedAt']),
      courier: JsonRead.string(m['courier']),
      trackingNo: JsonRead.string(m['trackingNo']),
      shipper: JsonRead.string(m['shipper']),
      deliveredBy: JsonRead.string(m['deliveredBy']),
      hasSignature: JsonRead.boolean(m['hasSignature']),
    );
  }

  final String packageType;
  final String weightKg;
  final String cbm;
  final String dimensions;
  final String condition;
  final String damageNote;
  final String arrivedBy;
  final String truckNo;
  final String driver;
  final String receivedBy;

  /// "yyyy-MM-ddTHH:mm" Malaysia time.
  final String receivedAt;
  final String courier;
  final String trackingNo;
  final String shipper;
  final String deliveredBy;
  final bool hasSignature;

  /// The "How it came" rows for the WR screen (empty ones left out).
  List<(String, String)> get cameRows => [
        if (arrivedBy.isNotEmpty) ('Came by', warehouseArrivedByLabel(arrivedBy)),
        if (courier.isNotEmpty) ('Courier', warehouseCourierLabel(courier)),
        if (trackingNo.isNotEmpty) ('Tracking no', trackingNo),
        if (truckNo.isNotEmpty) ('Truck', truckNo),
        if (driver.isNotEmpty) ('Driver', driver),
        if (deliveredBy.isNotEmpty) ('Handed over by', deliveredBy),
        if (hasSignature) ('Signature', 'Signed'),
        if (receivedBy.isNotEmpty) ('Received by', receivedBy),
        if (receivedAt.isNotEmpty) ('Received at', receivedAt.replaceFirst('T', ' ')),
      ];

  /// The "What arrived" rows for the WR screen (empty ones left out).
  List<(String, String)> get arrivedRows => [
        if (packageType.isNotEmpty) ('Package', warehousePackageLabel(packageType)),
        if (weightKg.isNotEmpty) ('Weight', '$weightKg kg'),
        if (cbm.isNotEmpty) ('CBM', '$cbm m³'),
        if (dimensions.isNotEmpty) ('Size', dimensions),
        if (condition.isNotEmpty) ('Condition', warehouseConditionLabel(condition)),
        if (damageNote.isNotEmpty) ('What is wrong', damageNote),
        if (shipper.isNotEmpty) ('Shipper', shipper),
      ];
}

/// Tracking no, shipper, marks on the cargo and who linked the job (Java `CargoRef`, ws1-09).
class WarehouseCargoRef {
  const WarehouseCargoRef(
      {this.trackingNo = '', this.shipper = '', this.cargoMarks = '', this.linkedAt = '', this.linkedBy = ''});

  static WarehouseCargoRef? fromJava(dynamic value) {
    if (value is! Map) return null;
    final m = JsonRead.map(value);
    return WarehouseCargoRef(
      trackingNo: JsonRead.string(m['trackingNo']),
      shipper: JsonRead.string(m['shipper']),
      cargoMarks: JsonRead.string(m['cargoMarks']),
      linkedAt: JsonRead.string(m['linkedAt']),
      linkedBy: JsonRead.string(m['linkedBy']),
    );
  }

  final String trackingNo;
  final String shipper;
  final String cargoMarks;
  final String linkedAt;
  final String linkedBy;
}

/// A storage place of a port (Java `WarehouseOpsRepository.Location`, ws1-10).
class WarehouseStoragePlace {
  const WarehouseStoragePlace(
      {required this.id,
      required this.berth,
      required this.code,
      this.portName = '',
      this.name = '',
      this.kind = 'RACK',
      this.active = true});

  factory WarehouseStoragePlace.fromJava(Map<String, dynamic> m) => WarehouseStoragePlace(
        id: JsonRead.integer(m['id']),
        berth: JsonRead.string(m['berth']),
        portName: JsonRead.string(m['portName']),
        code: JsonRead.string(m['code']),
        name: JsonRead.string(m['name']),
        kind: JsonRead.string(m['kind']),
        active: m['active'] == null || JsonRead.boolean(m['active']),
      );

  final int id;
  final String berth;
  final String portName;
  final String code;
  final String name;
  final String kind;
  final bool active;

  bool get isHold => kind == 'HOLD';

  /// What the place puts in Where stored: "R1-A-2 · Rack 1 level A" (same as the server and the web).
  String get text {
    final n = name.trim();
    return n.isEmpty || n.toUpperCase() == code.toUpperCase() ? code : '$code · $n';
  }
}

/// "WESTPORT- B13" → "WESTPORT".
String warehouseShortPort(String berth) => berth.split('-').first.trim().toUpperCase();

/// The active places of the chosen port, HOLD last (same as the web's `placesForPort`).
List<WarehouseStoragePlace> warehousePlacesForPort(List<WarehouseStoragePlace> places, String port) {
  final want = warehouseShortPort(port).replaceAll(RegExp(r'\s'), '');
  if (want.isEmpty) return const [];
  final list = places
      .where((p) => p.active && warehouseShortPort(p.berth).replaceAll(RegExp(r'\s'), '') == want)
      .toList()
    ..sort((a, b) {
      final hold = (a.isHold ? 1 : 0) - (b.isHold ? 1 : 0);
      return hold != 0 ? hold : a.code.compareTo(b.code);
    });
  return list;
}

/// A release order from Customer Service (Java `WarehouseOpsRepository.ReleaseOrder`, ws1-10).
class WarehouseReleaseOrder {
  const WarehouseReleaseOrder({
    required this.id,
    required this.pieces,
    required this.status,
    this.collectBy = '',
    this.vehicleNo = '',
    this.plannedAt = '',
    this.note = '',
    this.createdByName = '',
  });

  factory WarehouseReleaseOrder.fromJava(Map<String, dynamic> m) => WarehouseReleaseOrder(
        id: JsonRead.integer(m['id']),
        pieces: JsonRead.integer(m['pieces']),
        status: JsonRead.string(m['status']).toUpperCase(),
        collectBy: JsonRead.string(m['collectBy']),
        vehicleNo: JsonRead.string(m['vehicleNo']),
        plannedAt: JsonRead.string(m['plannedAt']),
        note: JsonRead.string(m['note']),
        createdByName: JsonRead.string(m['createdByName']),
      );

  final int id;
  final int pieces;

  /// OPEN | READY | DONE | CANCELLED.
  final String status;
  final String collectBy;
  final String vehicleNo;
  final String plannedAt;
  final String note;
  final String createdByName;

  bool get isOpen => status == 'OPEN' || status == 'READY';

  /// "RO-12 · 3 pieces · ABC Sdn Bhd · 2026-12-09 10:30 · ready", as the web's select shows it.
  String get text => [
        'RO-$id',
        '$pieces ${pieces == 1 ? 'piece' : 'pieces'}',
        if (collectBy.isNotEmpty) collectBy,
        if (plannedAt.isNotEmpty) _minutes(plannedAt),
        if (status == 'READY') 'ready',
      ].join(' · ');
}

/// `2026-12-09T10:30:00` → `2026-12-09 10:30`.
String _minutes(String t) {
  final s = t.replaceFirst('T', ' ');
  return s.length > 16 ? s.substring(0, 16) : s;
}

/// The job's load-line pieces against what is counted (web `expectedText`); null when there are no load lines.
String? warehouseExpectedText(double? expected, int? counted) {
  if (expected == null || expected <= 0 || counted == null) return null;
  final e = expected.round();
  if (counted == e) return 'Matches the job: $e expected.';
  return counted < e ? "SHORT: ${e - counted} less than the job's $e." : "OVER: ${counted - e} more than the job's $e.";
}

/// "350 KG", "2 tons": a weight, not a piece count (same rule as the server and the web).
bool warehouseLooksLikeWeight(String text) =>
    RegExp(r'\d[\d.,]*\s*(kg|kgs|kilo|kilos|ton|tons|tonne|tonnes|mt|lbs?|g)\b', caseSensitive: false).hasMatch(text);

/// The job's quantity (when it starts with a plain number) against the pieces taken in; null when not a number.
({int expected, int diff})? warehouseShortOrOver(String jobQuantity, int received) {
  final m = RegExp(r'^\s*(\d{1,6})\b').firstMatch(jobQuantity);
  if (m == null || received < 1) return null;
  final expected = int.parse(m.group(1)!);
  return (expected: expected, diff: received - expected);
}

const String warehouseNoJobClue =
    'Type the AWB / tracking no, the shipper or what is written on the cargo, so Customer Service can find whose cargo it is.';

/// What the Stock In form holds besides the photos and the signature.
class WarehouseStockInDraft {
  const WarehouseStockInDraft({
    this.saleOrderId,
    this.noJob = false,
    this.port = '',
    this.whereStored = '',
    this.pieces = '',
    this.piecesCount = '',
    this.locationId,
    this.cargoType = 'GENERAL',
    this.packageType = '',
    this.weightKg = '',
    this.cbm = '',
    this.dimensions = '',
    this.condition = 'GOOD',
    this.damageNote = '',
    this.dateIn = '',
    this.dateInReason = '',
    this.arrivedBy = '',
    this.truckNo = '',
    this.driver = '',
    this.receivedBy = '',
    this.receivedTime = '',
    this.courier = '',
    this.trackingNo = '',
    this.shipper = '',
    this.cargoMarks = '',
    this.deliveredBy = '',
  });

  final int? saleOrderId;
  final bool noJob;
  final String port;
  final String whereStored;
  final String pieces;
  final String piecesCount;
  final int? locationId;
  final String cargoType;
  final String packageType;
  final String weightKg;
  final String cbm;
  final String dimensions;
  final String condition;
  final String damageNote;

  /// yyyy-MM-dd; empty = today.
  final String dateIn;
  final String dateInReason;
  final String arrivedBy;
  final String truckNo;
  final String driver;
  final String receivedBy;

  /// HH:mm; empty = now.
  final String receivedTime;
  final String courier;
  final String trackingNo;
  final String shipper;
  final String cargoMarks;
  final String deliveredBy;

  /// The multipart fields the server reads (photos and signature apart); empty values are left out.
  Map<String, String> get fields {
    final out = <String, String>{
      if (!noJob && saleOrderId != null && saleOrderId! > 0) 'saleOrderId': '$saleOrderId',
      if (noJob) 'noJob': 'true',
      'whereStored': whereStored.trim(),
      'port': port.trim(),
      'pieces': pieces.trim(),
      'piecesCount': piecesCount.trim(),
      if (locationId != null) 'locationId': '$locationId',
      // GENERAL is the default: sent only with a place, so a server before ws1-10 keeps the old save
      if (cargoType.isNotEmpty && (cargoType != 'GENERAL' || locationId != null)) 'cargoType': cargoType,
      'packageType': packageType,
      'weightKg': weightKg.trim().replaceAll(',', ''),
      'cbm': cbm.trim().replaceAll(',', ''),
      'dimensions': dimensions.trim(),
      // GOOD is sent as the web does (it is what the person saw)
      'condition': condition,
      'damageNote': condition == 'GOOD' ? '' : damageNote.trim(),
      'dateIn': dateIn.trim(),
      'dateInReason': dateInReason.trim(),
      'arrivedBy': arrivedBy,
      'truckNo': arrivedBy.endsWith('_TRUCK') ? truckNo.trim() : '',
      'driver': arrivedBy.endsWith('_TRUCK') ? driver.trim() : '',
      'receivedBy': receivedBy.trim(),
      'receivedTime': receivedTime.trim(),
      'courier': arrivedBy == 'COURIER' ? courier : '',
      'trackingNo': trackingNo.trim(),
      'shipper': shipper.trim(),
      'cargoMarks': noJob ? cargoMarks.trim() : '',
      'deliveredBy': deliveredBy.trim(),
    };
    out.removeWhere((_, v) => v.isEmpty);
    return out;
  }
}

/// yyyy-MM-dd of a date.
String warehouseIsoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// What is wrong with the Stock In form before it is sent, or null (web `draftProblem`). [today] yyyy-MM-dd and
/// [nowTime] HH:mm on the Malaysia clock.
String? warehouseStockInProblem(WarehouseStockInDraft d,
    {required bool hasPhoto, required String today, required String nowTime}) {
  if (!d.noJob && (d.saleOrderId ?? 0) <= 0) return 'Pick a job number from the list, or tick "No job yet".';
  if (d.port.trim().isEmpty) return 'Pick the port from the list.';
  if (d.noJob && d.piecesCount.trim().isEmpty) return 'Type the number of pieces (there is no job to take it from).';
  if (d.noJob && [d.trackingNo, d.shipper, d.cargoMarks].every((v) => v.trim().isEmpty)) return warehouseNoJobClue;
  if (d.arrivedBy == 'COURIER' && d.courier.trim().isEmpty) return 'Pick which courier brought it (DHL, FedEx …).';
  if (d.whereStored.trim().isEmpty) return 'Type where the cargo is stored.';
  final count = d.piecesCount.trim();
  if (count.isNotEmpty && (!RegExp(r'^\d{1,9}$').hasMatch(count) || int.parse(count) < 1)) {
    return 'Number of pieces must be a whole number, 1 or more.';
  }
  if (count.isEmpty && warehouseLooksLikeWeight(d.pieces)) {
    return 'Type the number of pieces: "${d.pieces.trim()}" looks like a weight, not a count.';
  }
  if (d.condition.isNotEmpty && d.condition != 'GOOD' && d.damageNote.trim().isEmpty) {
    return 'Write what is wrong with the cargo (${d.condition.toLowerCase()}).';
  }
  for (final (value, label) in [(d.weightKg, 'Weight (kg)'), (d.cbm, 'CBM')]) {
    final v = value.trim().replaceAll(',', '');
    if (v.isNotEmpty && !RegExp(r'^\d+(\.\d+)?$').hasMatch(v)) return '$label must be a number.';
  }
  if (d.arrivedBy.endsWith('_TRUCK') && d.truckNo.trim().isEmpty) return 'Type or pick the truck number the cargo came on.';
  final time = d.receivedTime.trim();
  if (time.isNotEmpty && !RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) return 'Time received must be like 14:30.';
  final dateIn = d.dateIn.trim();
  if (time.isNotEmpty && (dateIn.isEmpty || dateIn == today) && time.compareTo(nowTime) > 0) {
    return 'Time received cannot be later than now.';
  }
  if (dateIn.isNotEmpty && dateIn.compareTo(today) > 0) return 'Date in cannot be in the future.';
  if (dateIn.isNotEmpty && dateIn.compareTo(today) < 0 && d.dateInReason.trim().isEmpty) {
    return 'Type why the cargo came in earlier than today.';
  }
  if (!hasPhoto) return 'Take a photo of the cargo.';
  return null;
}

/// By truck or returned: who collected it goes on the Delivery Note (ws1-10, web `needsCollector`).
bool warehouseNeedsCollector(String? reason) => reason == 'DELIVERED_TRUCK' || reason == 'RETURNED';

const String warehouseCollectorNeeded = 'Type the name of the person who collected the cargo.';
