import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/zb_paper/zb_paper_api.dart';
import 'package:maleva/core/zb_paper/zb_paper_form.dart';

import '../network/java_api_client_test.dart' show QueueAdapter;

Map<String, dynamic> ok(Object? data) => {'IsSuccess': true, 'StatusCode': 200, 'Message': 'Success', 'Data1': data};

const Map<String, dynamic> westport = {
  'ready': false,
  'missing': ['Consignor address missing'],
  'warnings': ['Pre-alert ETA 19/11 08:00 and Vessel Entry ETA 19/11 10:00 differ — check'],
  'quantitySupported': true,
  'fields': {
    'invoiceNo': 'MY002606818', 'date': '2026-11-24',
    'malevaAddress': ['JALAN PELABUHAN BARAT', 'PULAU INDAH', '42000 PELABUHAN KLANG', 'SELANGOR'],
    'portLabel': 'WEST PORT', 'consignorName': 'MASTER OF HSL KAUAI', 'consignorAddress': null,
    'description': 'SHIP SPARES IN TRANSIT', 'packages': '2 PKGS', 'weightKg': 7.5, 'valueRm': 445.0,
    'currency': 'USD', 'rate': 4.45, 'declaredValue': 100,
  },
};

/// The ZB paper on the shared Java endpoints, read as they answer (change zb-paper-in-app).
void main() {
  late QueueAdapter adapter;
  late ZbPaperApi api;

  setUp(() {
    adapter = QueueAdapter();
    api = ZbPaperApi(Dio(BaseOptions(baseUrl: 'https://java.test'))..httpClientAdapter = adapter, companyId: () => 6);
  });

  test('the check is read as Java answers it, with the port name under the address', () async {
    adapter.replies.add((200, jsonEncode(ok(westport))));

    final check = await api.check(40);

    expect(adapter.requests.last.uri.toString(), 'https://java.test/api/sale-orders/40/zb-paper/check?companyId=6');
    expect(check.ready, isFalse);
    expect(check.missing, ['Consignor address missing']);
    expect(check.warnings, hasLength(1));
    expect(check.quantitySupported, isTrue);
    expect(check.fields.malevaAddress.first, 'JALAN PELABUHAN BARAT');
    expect(check.fields.portLabel, 'WEST PORT');
    expect(check.fields.weightKg, 7.5);
    expect(check.fields.consignorAddress, '');
  });

  test('an older server with no port name and no lists still reads', () {
    final check = ZbPaperCheck.fromJava({'ready': true, 'fields': {'invoiceNo': 'MY1'}});
    expect(check.ready, isTrue);
    expect(check.missing, isEmpty);
    expect(check.fields.portLabel, '');
    expect(check.fields.malevaAddress, isEmpty);
  });

  test('saving sends the body and answers the new check', () async {
    adapter.replies.add((200, jsonEncode(ok({...westport, 'ready': true, 'missing': []}))));

    final check = await api.saveFields(40, {'consignorAddress': 'ROOM 1'});

    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.uri.toString(), 'https://java.test/api/sale-orders/40/zb-paper/fields?companyId=6');
    expect(adapter.requests.last.data, {'consignorAddress': 'ROOM 1'});
    expect(check.ready, isTrue);
  });

  test('a refusal is the server message', () async {
    adapter.replies.add((409, jsonEncode({'IsSuccess': false, 'StatusCode': 409, 'Message': 'run zb4-01 first'})));
    expect(() => api.saveFields(40, const {}),
        throwsA(isA<ApiFailure>().having((f) => f.message, 'message', 'run zb4-01 first')));
  });

  group('form rules (as the web window)', () {
    final fields = ZbPaperFields.fromJava(Map<String, dynamic>.from(westport['fields'] as Map));

    test('the typed fields come from the check', () {
      final form = ZbPaperForm.of(fields);
      expect(form.declaredValue, '100');
      expect(form.declaredCurrency, 'USD');
      expect(form.declaredRate, '4.45');
      expect(form.weightKg, '7.5');
      expect(form.description, 'SHIP SPARES IN TRANSIT');
      // no declared value sent: worked back from the RM value and the rate
      expect(declaredValueOf(const ZbPaperFields(valueRm: 445, currency: 'USD', rate: 4.45)), '100');
      expect(declaredValueOf(const ZbPaperFields(valueRm: 445, currency: 'MYR')), '445');
      expect(const ZbPaperForm().declaredCurrency, 'RM');
    });

    test('a foreign currency needs its rate; numbers must be numbers', () {
      expect(validateZbPaperForm(const ZbPaperForm(declaredValue: '100', declaredCurrency: 'usd')), 'Enter the USD to RM rate');
      expect(validateZbPaperForm(const ZbPaperForm(declaredValue: '100', declaredCurrency: 'USD', declaredRate: '4.45')), isNull);
      expect(validateZbPaperForm(const ZbPaperForm(declaredValue: 'abc')), 'Declared value must be a number');
      expect(validateZbPaperForm(const ZbPaperForm(weightKg: '0')), 'Weight must be a number more than 0');
      expect(validateZbPaperForm(const ZbPaperForm(declaredValue: '1,250.50')), isNull);
    });

    test('the save body: RM sends no rate, packages and weight only when the server can store them', () {
      const form = ZbPaperForm(consignorName: ' MASTER OF X ', consignorAddress: 'ROOM 1', declaredValue: '1,250.5',
          declaredCurrency: 'rm', declaredRate: '4', description: 'SPARES', packages: '2 PKGS', weightKg: '7.5');
      expect(toZbPaperBody(form), {
        'consignorName': 'MASTER OF X', 'consignorAddress': 'ROOM 1', 'declaredValue': 1250.5,
        'declaredCurrency': 'RM', 'declaredRate': null, 'description': 'SPARES',
      });
      final withQuantity = toZbPaperBody(form, withQuantity: true);
      expect(withQuantity['packages'], '2 PKGS');
      expect(withQuantity['weightKg'], 7.5);
    });

    test('Print is off while something is missing or a change is not saved', () {
      final notReady = ZbPaperCheck.fromJava(westport);
      final ready = ZbPaperCheck.fromJava({...westport, 'ready': true, 'missing': []});
      expect(zbPrintBlockReason(notReady, dirty: false), 'Fill in what is missing first');
      expect(zbPrintBlockReason(ready, dirty: true), 'Save the changes first');
      expect(zbPrintBlockReason(ready, dirty: false), isNull);
      final saved = ZbPaperForm.of(fields);
      expect(saved.differsFrom(ZbPaperForm.of(fields)), isFalse);
      expect(const ZbPaperForm(consignorAddress: 'A').differsFrom(const ZbPaperForm()), isTrue);
    });
  });
}
