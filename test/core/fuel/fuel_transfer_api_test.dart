import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/fuel/fuel_transfer_api.dart';
import 'package:maleva/core/network/api_failure.dart';

import '../network/java_api_client_test.dart' show QueueAdapter;

Map<String, dynamic> ok(Object? data) => {'IsSuccess': true, 'StatusCode': 200, 'Message': 'Success', 'Data1': data};

final lookupsJson = {
  'ready': true,
  'ports': ['WESTPORT', 'NORTHPORT', 'PTP'],
  'vehicles': [
    {'id': 3, 'name': 'JWS 7151', 'kind': 'OWN_TRUCK', 'homePort': null},
    {'id': 5, 'name': 'VBC 1100', 'kind': 'OWN_TRUCK', 'homePort': null},
    {'id': 9, 'name': 'FL 02', 'kind': 'FORKLIFT', 'homePort': 'WESTPORT'},
  ],
  'people': [
    {'key': 'E4', 'employeeId': 4, 'driverId': null, 'name': 'ALI', 'kind': 'EMPLOYEE'},
    {'key': 'D7', 'employeeId': null, 'driverId': 7, 'name': 'RAVI', 'kind': 'DRIVER'},
  ],
  'me': 'D7',
  'myTruckId': 3,
};

/// The shared Java /api/fuel-transfers, read as it answers (change ft1-fuel-transfer).
void main() {
  late QueueAdapter adapter;
  late FuelTransferApi api;

  setUp(() {
    adapter = QueueAdapter();
    api = FuelTransferApi(Dio(BaseOptions(baseUrl: 'https://java.test'))..httpClientAdapter = adapter);
  });

  RequestOptions last() => adapter.requests.last;

  group('lookups', () {
    test('reads the Java fields as sent', () async {
      adapter.replies.add((200, jsonEncode(ok(lookupsJson))));

      final l = await api.lookups();

      expect(last().uri.toString(), 'https://java.test/api/fuel-transfers/lookups');
      expect(l.ready, isTrue);
      expect(l.ports, ['WESTPORT', 'NORTHPORT', 'PTP']);
      expect(l.myTruck!.name, 'JWS 7151');
      expect(l.mePerson!.driverId, 7);
      // forklifts first, never the From truck
      expect(l.toChoices.map((v) => v.id), [9, 5]);
      expect(l.toChoices.first.homePort, 'WESTPORT');
      expect(l.toChoices.first.label, 'FL 02 (Forklift)');
      // me first
      expect(l.peopleMeFirst.map((p) => p.key), ['D7', 'E4']);
    });

    test('no truck and not ready', () {
      final l = FuelTransferLookups.fromJava({'ready': false, 'myTruckId': null, 'me': null});
      expect(l.ready, isFalse);
      expect(l.myTruck, isNull);
      expect(l.mePerson, isNull);
      expect(l.ports, isEmpty);
    });
  });

  test('the list sends the month and answers rows newest first', () async {
    adapter.replies.add((200, jsonEncode(ok({
      'ready': true,
      'litres': 70.0,
      'rows': [
        {'id': 1, 'at': '2026-11-02T08:15:00', 'port': 'WESTPORT', 'fromTruckId': 3, 'fromTruck': 'JWS 7151',
          'toTruckId': 9, 'toTruck': 'FL 02', 'toKind': 'FORKLIFT', 'litres': 30, 'doneByEmployeeId': null,
          'doneByDriverId': 7, 'doneByName': 'RAVI', 'remarks': null, 'photoPath': null},
        {'id': 2, 'at': '2026-11-20T14:00:00', 'port': 'PTP', 'toTruckId': 5, 'toTruck': 'VBC 1100',
          'toKind': 'OWN_TRUCK', 'litres': 40.5},
      ],
      'byPort': [],
      'byVehicle': [],
    }))));

    final list = await api.list(from: DateTime(2026, 11), to: DateTime(2026, 11, 30));

    expect(last().uri.toString(), 'https://java.test/api/fuel-transfers?from=2026-11-01&to=2026-11-30');
    expect(list.rows.map((r) => r.id), [2, 1]);
    final r = list.rows.last;
    expect(r.at, DateTime(2026, 11, 2, 8, 15));
    expect(r.doneByDriverId, 7);
    expect(r.doneByName, 'RAVI');
    expect(r.remarks, '');
    expect(list.rows.first.litres, 40.5);
    expect(list.litres, 70.0);
  });

  test('save posts the body as built, delete by id', () async {
    adapter.replies
      ..add((200, jsonEncode(ok({'id': 12, 'at': '2026-11-30T09:05:00', 'litres': 25}))))
      ..add((200, jsonEncode(ok(null))));

    final body = fuelTransferBody(
      at: DateTime(2026, 11, 30, 9, 5),
      port: 'WESTPORT',
      fromTruckId: 3,
      toTruckId: 9,
      litres: 25,
      doneBy: const FuelTransferPerson(key: 'D7', driverId: 7, name: 'RAVI'),
      remarks: ' night shift ',
    );
    final saved = await api.save(body);

    expect(saved.id, 12);
    expect(last().method, 'POST');
    expect(last().data, {
      'id': null, 'at': '2026-11-30T09:05:00', 'port': 'WESTPORT', 'fromTruckId': 3, 'toTruckId': 9, 'litres': 25.0,
      'doneByEmployeeId': null, 'doneByDriverId': 7, 'remarks': 'night shift', 'photoPath': null,
    });

    await api.delete(12);
    expect(last().method, 'DELETE');
    expect(last().uri.toString(), 'https://java.test/api/fuel-transfers/12');
  });

  test('an employee as done by sends only the employee id', () {
    final body = fuelTransferBody(
        at: DateTime(2026, 1, 2, 3, 4, 5), port: 'PTP', fromTruckId: 3, toTruckId: 5, litres: 10,
        doneBy: const FuelTransferPerson(key: 'E4', employeeId: 4, name: 'ALI'));
    expect(body['at'], '2026-01-02T03:04:05');
    expect(body['doneByEmployeeId'], 4);
    expect(body['doneByDriverId'], isNull);
  });

  test('a refusal keeps the server message', () async {
    adapter.replies.add((400, jsonEncode({'status': 400, 'message': 'Fuel can be given only from your own truck.'})));
    expect(() => api.save({'id': null}),
        throwsA(isA<ApiFailure>().having((f) => f.message, 'message', 'Fuel can be given only from your own truck.')));
  });

  group('fuelTransferProblem', () {
    String? p({bool ready = true, int? from = 3, int? to = 9, String? port = 'WESTPORT', String litres = '20'}) =>
        fuelTransferProblem(ready: ready, fromTruckId: from, toTruckId: to, port: port, litres: litres);

    test('a good transfer passes', () => expect(p(), isNull));
    test('not ready', () => expect(p(ready: false), fuelTransferNotReady));
    test('no truck', () => expect(p(from: null), fuelTransferNoTruck));
    test('no port', () => expect(p(port: ' '), 'Choose the port'));
    test('no to vehicle', () => expect(p(to: null), 'Choose the vehicle that gets the fuel'));
    test('to the same truck', () => expect(p(to: 3), 'The fuel must go to another vehicle'));
    test('litres empty, zero, too high', () {
      expect(p(litres: ''), 'Type the litres');
      expect(p(litres: '0'), 'Type the litres');
      expect(p(litres: '1000'), isNull);
      expect(p(litres: '1000.5'), 'Litres look too high (max 1000)');
    });
  });
}
