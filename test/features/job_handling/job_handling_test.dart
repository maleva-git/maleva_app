import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/sale_order/job_handling_api.dart';
import 'package:maleva/features/job_handling/job_handling_models.dart';

/// Answers each `METHOD /path` with a scripted reply and keeps the requests.
class RouteAdapter implements HttpClientAdapter {
  final Map<String, (int, String)> replies = {};
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancelFuture) async {
    requests.add(options);
    final (status, body) = replies['${options.method} ${options.path}'] ?? (404, '{}');
    return ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

String ok(Object? data) => jsonEncode({'IsSuccess': true, 'StatusCode': 200, 'Data1': data});

/// js1-js4 in the app: the Java fields read as they are, and the web's words and rules.
void main() {
  late RouteAdapter adapter;
  late JobHandlingApi api;

  setUp(() {
    adapter = RouteAdapter();
    api = JobHandlingApi(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter);
  });

  group('history', () {
    test('reads the Java history and words each row as the web does', () async {
      adapter.replies['GET /api/sale-orders/5/history'] = (
        200,
        ok({
          'saleOrderId': 5,
          'jobNo': 'MY0001',
          'rtis': [
            {'rtiId': 9, 'rtiNo': 'RTI-9', 'pickupAddress': 'PTP', 'deliveryAddress': 'SHAH ALAM'}
          ],
          'entries': [
            {
              'id': 1,
              'eventType': 'STATUS',
              'fieldName': 'jStatus',
              'fromValue': 'ASSIGNED',
              'toValue': 'DELIVERY DONE',
              'note': 'CS board',
              'employeeName': 'SHALINI',
              'eventAt': '2026-11-16T09:30:00'
            },
            {
              'id': 2,
              'eventType': 'FIELD',
              'fieldName': 'eta',
              'fromValue': '2026-11-12T00:00:00',
              'toValue': '2026-11-14T08:15:00',
              'employeeName': null,
              'eventAt': '2026-11-15T10:00:00'
            },
            {'id': 3, 'eventType': 'CANCEL_REASON', 'toValue': 'Price', 'fromValue': 'Duplicate', 'note': 'too high'},
          ],
        })
      );

      final h = await api.history(5);

      expect(h.jobNo, 'MY0001');
      expect(h.rtis.single.rtiNo, 'RTI-9');
      expect(jobEventLabel(h.entries[0].eventType), 'Status changed');
      expect(describeJobEntry(h.entries[0]), 'Status: ASSIGNED → DELIVERY DONE');
      expect(jobEntryBy(h.entries[0]), 'by SHALINI · CS board');
      expect(describeJobEntry(h.entries[1]), 'ETA: 12/11/2026 → 14/11/2026 08:15');
      expect(jobEntryBy(h.entries[1]), '');
      expect(describeJobEntry(h.entries[2]), 'Price — too high (was Duplicate)');
    });

    test('empty lists stay empty; a refusal keeps the server message', () async {
      adapter.replies['GET /api/sale-orders/6/history'] = (200, ok({'saleOrderId': 6}));
      expect((await api.history(6)).entries, isEmpty);

      adapter.replies['GET /api/sale-orders/7/history'] = (404, jsonEncode({'message': 'Job was not found'}));
      expect(() => api.history(7), throwsA(isA<ApiFailure>().having((f) => f.message, 'message', 'Job was not found')));
    });
  });

  group('cancel reason', () {
    test('a cancelled job with no reason needs one; the save sends code and trimmed note', () async {
      adapter.replies['GET /api/sale-orders/5/cancel-reason'] = (200, ok({'saleOrderId': 5, 'cancelled': true, 'code': null}));
      adapter.replies['PUT /api/sale-orders/5/cancel-reason'] =
          (200, ok({'saleOrderId': 5, 'cancelled': true, 'code': 'OTHER', 'label': 'Other', 'note': 'x'}));

      expect((await api.cancelReason(5)).needsReason, isTrue);
      final saved = await api.saveCancelReason(5, reason: 'OTHER', note: '  x  ');

      expect(saved.needsReason, isFalse);
      expect(adapter.requests.last.data, {'reason': 'OTHER', 'note': 'x'});
    });

    test('blank note is sent as null; the rules match the web', () async {
      adapter.replies['PUT /api/sale-orders/5/cancel-reason'] = (200, ok({'saleOrderId': 5, 'cancelled': true, 'code': 'PRICE'}));
      await api.saveCancelReason(5, reason: 'PRICE', note: '   ');
      expect(adapter.requests.last.data, {'reason': 'PRICE', 'note': null});

      const other = CancelReasonOption(code: 'OTHER', label: 'Other', noteRequired: true);
      const price = CancelReasonOption(code: 'PRICE', label: 'Price', noteRequired: false);
      expect(canSaveCancelReason(null, 'a'), isFalse);
      expect(canSaveCancelReason(other, ' '), isFalse);
      expect(canSaveCancelReason(other, 'why'), isTrue);
      expect(canSaveCancelReason(price, ''), isTrue);
      expect(isCancelStatusLabel('Z-CANCEL'), isTrue);
      expect(isCancelStatusLabel('JOB COMPLETED'), isFalse);
      expect(isCancelStatusLabel(null), isFalse);
    });
  });

  group('handled by', () {
    test('reads the owner and sends only the employee id on a change', () async {
      adapter.replies['GET /api/sale-orders/5/handled-by'] = (
        200,
        ok({'saleOrderId': 5, 'ready': true, 'handledById': 11, 'handledByName': 'SHALINI', 'source': 'CREATOR', 'canChange': false})
      );
      adapter.replies['PUT /api/sale-orders/5/handled-by'] = (
        200,
        ok({'saleOrderId': 5, 'ready': true, 'handledById': 22, 'handledByName': 'ANNA', 'source': 'CHANGED', 'canChange': true})
      );

      final h = await api.handledBy(5);
      expect(h.handledByName, 'SHALINI');
      expect(handlerSourceText(h.source), 'who created the job');
      expect(h.canChange, isFalse);

      final changed = await api.changeHandledBy(5, 22);
      expect(changed.handledById, 22);
      expect(adapter.requests.last.data, {'employeeId': 22});
      expect(handlerSourceText('CHANGED'), 'changed by a leader');
      expect(handlerSourceText('DEFAULT'), 'not saved yet');
    });

    test('people: Customer Service first, then by name; search by name or role', () async {
      adapter.replies['GET /api/customers/handler-people'] = (
        200,
        ok([
          {'id': 1, 'name': 'ZARA', 'roleId': 200, 'roleName': 'Admin'},
          {'id': 2, 'name': 'anna', 'roleId': 300, 'roleName': 'Customer Service'},
          {'id': 3, 'name': 'BALA', 'roleId': 300, 'roleName': 'Customer Service'},
          {'id': 0, 'name': 'BROKEN', 'roleId': 300, 'roleName': 'x'},
        ])
      );
      final people = await api.handlerPeople();

      expect(people.map((p) => p.id), [1, 2, 3]);
      expect(filterHandlerPeople(people, '').map((p) => p.name), ['anna', 'BALA', 'ZARA']);
      expect(filterHandlerPeople(people, 'admin').map((p) => p.name), ['ZARA']);
      expect(filterHandlerPeople(people, 'BAL').map((p) => p.name), ['BALA']);
    });
  });

  group('CS workload', () {
    test('reads people, jobs and limits; a person\'s view puts waiting last, most days first', () async {
      adapter.replies['GET /api/sale-orders/workload'] = (
        200,
        ok({
          'ready': true,
          'asOf': '2026-11-16T08:00:00',
          'people': [
            {'handledById': 11, 'name': 'SHALINI', 'open': 3, 'waiting': 1, 'stuck': 2, 'noDate': 0, 'oldestDays': 6},
            {'handledById': null, 'name': '', 'open': 1, 'waiting': 0, 'stuck': 0, 'noDate': 1, 'oldestDays': 0},
          ],
          'jobs': [
            {'id': 1, 'handledById': 11, 'status': 'WAITING FOR POD', 'state': 'STUCK', 'days': 2, 'reason': 'WAITING FOR POD 2 days (limit 1)'},
            {'id': 2, 'handledById': 11, 'status': 'ASSIGNED', 'state': 'WAITING', 'days': 9, 'reason': ''},
            {'id': 3, 'handledById': 11, 'status': 'ASSIGNED', 'state': 'STUCK', 'days': 6, 'reason': 'Pickup passed 6 days'},
            {'id': 4, 'handledById': null, 'status': 'ASSIGNED', 'state': 'NO_DATE', 'days': 0, 'reason': ''},
          ],
          'officeLimits': {'WAITING FOR POD': 1, 'WAITING FOR BILLING': 3},
          'dateGraceDays': 2,
        })
      );

      final w = await api.workload();

      expect(w.ready, isTrue);
      expect(w.people.first.stuck, 2);
      expect(w.people.last.handledById, isNull);
      expect(w.officeLimits['WAITING FOR POD'], 1);
      expect(w.dateGraceDays, 2);
      expect(workloadJobsFor(w.jobs, everyone: false, person: 11, view: WorkloadView.all).map((j) => j.id), [3, 1, 2]);
      expect(workloadJobsFor(w.jobs, everyone: false, person: 11, view: WorkloadView.stuck).map((j) => j.id), [3, 1]);
      expect(workloadJobsFor(w.jobs, everyone: false, person: null, view: WorkloadView.all).map((j) => j.id), [4]);
      expect(workloadJobsFor(w.jobs, everyone: true, view: WorkloadView.noDate).map((j) => j.id), [4]);
      expect(workloadStateOf('whatever'), WorkloadState.noRule);
    });

    test('before hb-01 the page reads ready false; only Super Admin, Admin and Customer Service open it', () async {
      adapter.replies['GET /api/sale-orders/workload'] = (200, ok({'ready': false}));
      final w = await api.workload();
      expect(w.ready, isFalse);
      expect(w.jobs, isEmpty);

      expect(canOpenCsWorkload(100), isTrue);
      expect(canOpenCsWorkload(200), isTrue);
      expect(canOpenCsWorkload(300), isTrue);
      expect(canOpenCsWorkload(1000), isFalse);
      expect(canOpenCsWorkload(0), isFalse);
    });
  });

  test('history values: 00:00 shows the date only, empty shows a dash, other text is kept', () {
    expect(jobHistoryValue('2026-10-12T00:00:00'), '12/10/2026');
    expect(jobHistoryValue('at 2026-10-12T09:05 by truck'), 'at 12/10/2026 09:05 by truck');
    expect(jobHistoryValue('  '), '—');
    expect(jobHistoryValue(null), '—');
    expect(jobFieldLabel('handledBy'), 'Handled by');
    expect(jobFieldLabel('somethingNew'), 'somethingNew');
  });
}
