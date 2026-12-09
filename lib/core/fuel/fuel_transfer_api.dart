import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Litres one transfer may carry (a lorry tank is well under 1,000 L).
const double fuelTransferMaxLitres = 1000;

/// Shown (and save disabled) while the office has not run the ft-01 SQL.
const String fuelTransferNotReady = 'Fuel transfers can be saved once the office runs the update (ft-01).';
const String fuelTransferNoTruck = 'No truck assigned, ask the office';

/// A vehicle that can get fuel, as `/api/fuel-transfers/lookups` sends it (`id`, `name`, `kind`, `homePort`).
class FuelTransferVehicle {
  const FuelTransferVehicle({required this.id, required this.name, this.kind = '', this.homePort});

  factory FuelTransferVehicle.fromJava(Map<String, dynamic> json) => FuelTransferVehicle(
        id: JsonRead.integer(json['id']),
        name: JsonRead.string(json['name']).trim(),
        kind: JsonRead.string(json['kind']).trim(),
        homePort: JsonRead.stringOrNull(json['homePort'])?.trim(),
      );

  final int id;
  final String name;

  /// e.g. `FORKLIFT`, `OWN_TRUCK`.
  final String kind;
  final String? homePort;

  bool get isForklift => kind.toUpperCase() == 'FORKLIFT';
  String get label => isForklift ? '$name (Forklift)' : name;
}

/// Who did the transfer (`key` 'E<id>' or 'D<id>', `employeeId` / `driverId`, `name`, `kind` EMPLOYEE | DRIVER).
class FuelTransferPerson {
  const FuelTransferPerson({required this.key, this.employeeId, this.driverId, required this.name, this.kind = ''});

  factory FuelTransferPerson.fromJava(Map<String, dynamic> json) => FuelTransferPerson(
        key: JsonRead.string(json['key']).trim(),
        employeeId: JsonRead.intOrNull(json['employeeId']),
        driverId: JsonRead.intOrNull(json['driverId']),
        name: JsonRead.string(json['name']).trim(),
        kind: JsonRead.string(json['kind']).trim(),
      );

  final String key;
  final int? employeeId;
  final int? driverId;
  final String name;
  final String kind;
}

/// The form's lists, read as the Java `Lookups` record sends them.
class FuelTransferLookups {
  const FuelTransferLookups({
    this.ready = false,
    this.ports = const [],
    this.vehicles = const [],
    this.people = const [],
    this.me,
    this.myTruckId,
  });

  factory FuelTransferLookups.fromJava(dynamic data) {
    final json = JsonRead.map(data);
    final ports = json['ports'];
    return FuelTransferLookups(
      ready: JsonRead.boolean(json['ready']),
      ports: ports is List ? ports.map((p) => '$p'.trim()).where((p) => p.isNotEmpty).toList() : const [],
      vehicles: JsonRead.listOfMaps(json['vehicles']).map(FuelTransferVehicle.fromJava).where((v) => v.id != 0).toList(),
      people: JsonRead.listOfMaps(json['people']).map(FuelTransferPerson.fromJava).where((p) => p.key.isNotEmpty).toList(),
      me: JsonRead.stringOrNull(json['me']),
      myTruckId: JsonRead.intOrNull(json['myTruckId']),
    );
  }

  final bool ready;
  final List<String> ports;
  final List<FuelTransferVehicle> vehicles;
  final List<FuelTransferPerson> people;

  /// The signed-in person's key ('D<id>' for a driver).
  final String? me;
  final int? myTruckId;

  /// The driver's own truck; null when none is assigned. A truck missing from the list still shows by its id.
  FuelTransferVehicle? get myTruck {
    final id = myTruckId;
    if (id == null || id == 0) return null;
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return FuelTransferVehicle(id: id, name: 'Truck $id');
  }

  /// Vehicles that can get the fuel: forklifts first, never the From truck.
  List<FuelTransferVehicle> get toChoices {
    final others = vehicles.where((v) => v.id != myTruckId).toList();
    return [...others.where((v) => v.isForklift), ...others.where((v) => !v.isForklift)];
  }

  /// People with the signed-in person first.
  List<FuelTransferPerson> get peopleMeFirst {
    final mine = people.where((p) => p.key == me).toList();
    return [...mine, ...people.where((p) => p.key != me)];
  }

  FuelTransferPerson? get mePerson {
    for (final p in people) {
      if (p.key == me) return p;
    }
    return null;
  }
}

/// One transfer row of `GET /api/fuel-transfers` (Java `Row`, fields as sent).
class FuelTransferRow {
  const FuelTransferRow({
    required this.id,
    this.at,
    this.port = '',
    this.fromTruckId = 0,
    this.fromTruck = '',
    this.toTruckId = 0,
    this.toTruck = '',
    this.toKind = '',
    this.litres = 0,
    this.doneByEmployeeId,
    this.doneByDriverId,
    this.doneByName = '',
    this.remarks = '',
  });

  factory FuelTransferRow.fromJava(Map<String, dynamic> json) => FuelTransferRow(
        id: JsonRead.integer(json['id']),
        at: DateTime.tryParse(JsonRead.string(json['at'])),
        port: JsonRead.string(json['port']).trim(),
        fromTruckId: JsonRead.integer(json['fromTruckId']),
        fromTruck: JsonRead.string(json['fromTruck']).trim(),
        toTruckId: JsonRead.integer(json['toTruckId']),
        toTruck: JsonRead.string(json['toTruck']).trim(),
        toKind: JsonRead.string(json['toKind']).trim(),
        litres: JsonRead.number(json['litres']),
        doneByEmployeeId: JsonRead.intOrNull(json['doneByEmployeeId']),
        doneByDriverId: JsonRead.intOrNull(json['doneByDriverId']),
        doneByName: JsonRead.string(json['doneByName']).trim(),
        remarks: JsonRead.string(json['remarks']).trim(),
      );

  final int id;

  /// Local date and time of the transfer (the server's ISO local date-time).
  final DateTime? at;
  final String port;
  final int fromTruckId;
  final String fromTruck;
  final int toTruckId;
  final String toTruck;
  final String toKind;
  final double litres;
  final int? doneByEmployeeId;
  final int? doneByDriverId;
  final String doneByName;
  final String remarks;
}

/// The list answer: `ready`, `rows` (newest first here), `litres`.
class FuelTransferList {
  const FuelTransferList({this.ready = false, this.rows = const [], this.litres = 0});

  factory FuelTransferList.fromJava(dynamic data) {
    final json = JsonRead.map(data);
    final rows = JsonRead.listOfMaps(json['rows']).map(FuelTransferRow.fromJava).toList()
      ..sort((a, b) {
        final newer = b.at, older = a.at;
        if (newer == null || older == null) return b.id.compareTo(a.id);
        final c = newer.compareTo(older);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return FuelTransferList(ready: JsonRead.boolean(json['ready']), rows: rows, litres: JsonRead.number(json['litres']));
  }

  final bool ready;
  final List<FuelTransferRow> rows;
  final double litres;
}

/// 'YYYY-MM-DDTHH:mm:ss', the local date-time the server reads.
String fuelTransferAt(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)}T${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
}

/// Why the transfer cannot be saved, or null when it can. Pure (tested).
String? fuelTransferProblem({
  required bool ready,
  required int? fromTruckId,
  required int? toTruckId,
  required String? port,
  required String litres,
}) {
  if (!ready) return fuelTransferNotReady;
  if (fromTruckId == null || fromTruckId == 0) return fuelTransferNoTruck;
  if (port == null || port.trim().isEmpty) return 'Choose the port';
  if (toTruckId == null || toTruckId == 0) return 'Choose the vehicle that gets the fuel';
  if (toTruckId == fromTruckId) return 'The fuel must go to another vehicle';
  final l = double.tryParse(litres.trim());
  if (l == null || l <= 0) return 'Type the litres';
  if (l > fuelTransferMaxLitres) return 'Litres look too high (max ${fuelTransferMaxLitres.toInt()})';
  return null;
}

/// The POST body (Java `SaveRequest`).
Map<String, dynamic> fuelTransferBody({
  int? id,
  required DateTime at,
  required String port,
  required int fromTruckId,
  required int toTruckId,
  required double litres,
  FuelTransferPerson? doneBy,
  String remarks = '',
}) =>
    {
      'id': id,
      'at': fuelTransferAt(at),
      'port': port,
      'fromTruckId': fromTruckId,
      'toTruckId': toTruckId,
      'litres': litres,
      'doneByEmployeeId': doneBy?.employeeId,
      'doneByDriverId': doneBy?.employeeId == null ? doneBy?.driverId : null,
      'remarks': remarks.trim(),
      'photoPath': null,
    };

/// Fuel moved from a truck's tank to a forklift or another truck at a port: the shared Java `/api/fuel-transfers`
/// (change ft1-fuel-transfer; the web Fuel Entry page uses it too). Company and driver come from the token; a
/// driver sees and records only transfers out of the truck on their record. A refusal is an [ApiFailure] with
/// the server's message.
class FuelTransferApi {
  FuelTransferApi(this._dio);

  final Dio _dio;

  Future<FuelTransferLookups> lookups() async =>
      FuelTransferLookups.fromJava(await _send(() => _dio.get<dynamic>('/api/fuel-transfers/lookups')));

  /// Transfers from [from] to [to] (dates only).
  Future<FuelTransferList> list({required DateTime from, required DateTime to}) async =>
      FuelTransferList.fromJava(await _send(() => _dio.get<dynamic>('/api/fuel-transfers',
          queryParameters: {'from': fuelTransferAt(from).substring(0, 10), 'to': fuelTransferAt(to).substring(0, 10)})));

  /// Saves [body] (see [fuelTransferBody]); answers the saved row.
  Future<FuelTransferRow> save(Map<String, dynamic> body) async =>
      FuelTransferRow.fromJava(JsonRead.map(await _send(() => _dio.post<dynamic>('/api/fuel-transfers', data: body))));

  Future<void> delete(int id) async {
    await _send(() => _dio.delete<dynamic>('/api/fuel-transfers/$id'));
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
