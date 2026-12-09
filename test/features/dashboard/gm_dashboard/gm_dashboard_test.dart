import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/gm_dashboard/bloc/gm_dashboard_cubit.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_api.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_models.dart';

/// Answers each path with a fixed body and keeps the requests.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.answers);

  final Map<String, (int, Object)> answers;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final key = answers.keys.firstWhere((k) => options.path.endsWith(k), orElse: () => '');
    final (status, body) = answers[key] ?? (404, {'IsSuccess': false, 'Message': 'Not found'});
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _ok(Object data) => {'IsSuccess': true, 'StatusCode': 200, 'Message': 'Success', 'Data1': data};

final _summary = {
  'month': '2026-11',
  'year': 2026,
  'thisMonth': {'from': '2026-11-01', 'to': '2026-11-30', 'invoices': 12, 'amount': 3400.5, 'customers': 4},
  'lastMonth': {'from': '2026-10-01', 'to': '2026-10-31', 'invoices': 10, 'amount': 3000, 'customers': 3},
  'months': [
    {'month': 2, 'invoices': 5, 'amount': 200, 'lastYearInvoices': 1, 'lastYearAmount': 50},
    {'month': 1, 'invoices': 3, 'amount': 100, 'lastYearInvoices': 2, 'lastYearAmount': 80},
  ],
  'topCustomers': [
    {'customerId': 9, 'customerName': 'ACME', 'invoices': 2, 'amount': 900},
  ],
};

final _list = {
  'totalInvoices': 300,
  'totalAmount': 12000,
  'limit': 200,
  'rows': [
    {
      'id': 5,
      'invoiceNo': 'INV000044007',
      'invoiceDate': '2026-11-02',
      'customerId': 9,
      'customerName': 'ACME',
      'jobNo': 'MY002606603',
      'currency': 'USD ',
      'invoiceAmount': 120,
      'amount': 500,
    },
  ],
};

(GmInvoiceApi, _Adapter) _api(Map<String, (int, Object)> answers) {
  final adapter = _Adapter(answers);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adapter;
  return (GmInvoiceApi(dio), adapter);
}

void main() {
  group('GmSummary.fromJava', () {
    test('reads the contract names, months January first, missing parts as zero', () {
      final s = GmSummary.fromJava(_summary);
      expect(s.thisMonth.invoices, 12);
      expect(s.thisMonth.amount, 3400.5);
      expect(s.lastYear.invoices, 0);
      expect(s.months.map((m) => m.month), [1, 2]);
      expect(s.months.first.lastYearAmount, 80);
      expect(s.topCustomers.single.customerName, 'ACME');
      expect(s.topCustomersThisMonth, isEmpty);
    });
  });

  group('GmInvoiceList.fromJava', () {
    test('reads a row with its currency trimmed', () {
      final l = GmInvoiceList.fromJava(_list);
      final r = l.rows.single;
      expect((r.id, r.invoiceNo, r.currency, r.amount, r.jobNo), (5, 'INV000044007', 'USD', 500.0, 'MY002606603'));
      expect(r.invoiceDate, DateTime(2026, 11, 2));
    });
  });

  group('GmCustomerReport.fromJava', () {
    test('reads the lists, a missing change stays null', () {
      final r = GmCustomerReport.fromJava({
        'activeCustomers': 40,
        'stoppedCount': 3,
        'big': [
          {'customerId': 1, 'name': ' ACME ', 'jobsLast365': 120, 'changePct': -12.5, 'status': 'STEADY'},
        ],
        'oneTime': [
          {'customerId': 5, 'name': 'ONCE', 'changePct': null, 'lastJobDate': '2026-10-01'},
        ],
      });
      expect((r.activeCustomers, r.stoppedCount), (40, 3));
      expect((r.big.single.name, r.big.single.jobsLast365, r.big.single.changePct), ('ACME', 120, -12.5));
      expect(r.oneTime.single.changePct, isNull);
      expect(r.oneTime.single.lastJobDate, DateTime(2026, 10, 1));
      expect(r.bookingLess, isEmpty);
    });
  });

  group('GmSearch.query', () {
    test('leaves out empty parts and prefers the picked customer over the typed name', () {
      expect(const GmSearch().query(200), {'limit': 200});
      expect(
        GmSearch(from: DateTime(2026, 1, 1), to: DateTime(2026, 1, 31), invoiceNo: ' INV1 ', customer: 'ACME', customerId: 9)
            .query(500),
        {'from': '2026-01-01', 'to': '2026-01-31', 'invoiceNo': 'INV1', 'customerId': 9, 'limit': 500},
      );
      expect(const GmSearch(customer: 'acme').query(200), {'customer': 'acme', 'limit': 200});
    });
  });

  group('GmInvoiceApi', () {
    test('turns the print ticket into a full link', () async {
      final (api, _) = _api({
        '/5/print-ticket': (200, _ok({'Ticket': 't', 'FileName': 'INV1.pdf', 'Url': '/api/v1/sale-invoices/print/t/INV1.pdf'})),
      });
      expect(await api.printUrl(5), endsWith('/api/v1/sale-invoices/print/t/INV1.pdf'));
    });
  });

  group('GmDashboardCubit', () {
    test('loads the month and its invoices', () async {
      final (api, adapter) = _api({'/summary': (200, _ok(_summary)), '/list': (200, _ok(_list))});
      final cubit = GmDashboardCubit(api, clock: () => DateTime(2026, 11, 20));
      await cubit.load();
      expect(cubit.state.summary?.thisMonth.invoices, 12);
      expect(cubit.state.list.rows, hasLength(1));
      expect(cubit.state.canShowMore, isTrue);
      expect(adapter.requests.firstWhere((r) => r.path.endsWith('/summary')).queryParameters['month'], '2026-11');
      await cubit.close();
    });

    test('a 403 shows the GM-only notice', () async {
      final (api, _) = _api({
        '/summary': (403, {'IsSuccess': false, 'StatusCode': 403, 'Message': 'Only the GM and Super Admin can open this dashboard'}),
        '/list': (403, {'IsSuccess': false, 'StatusCode': 403, 'Message': 'Only the GM and Super Admin can open this dashboard'}),
      });
      final cubit = GmDashboardCubit(api, clock: () => DateTime(2026, 11, 20));
      await cubit.load();
      expect(cubit.state.forbidden, isTrue);
      await cubit.close();
    });

    test('never moves past this month', () async {
      final (api, _) = _api({'/summary': (200, _ok(_summary)), '/list': (200, _ok(_list))});
      final cubit = GmDashboardCubit(api, clock: () => DateTime(2026, 11, 20));
      expect(cubit.canGoNext, isFalse);
      await cubit.moveMonth(1);
      expect(cubit.state.month, DateTime(2026, 11));
      await cubit.moveMonth(-1);
      expect(cubit.state.month, DateTime(2026, 10));
      expect(cubit.canGoNext, isTrue);
      await cubit.close();
    });

    test('a customer search asks by the customer id', () async {
      final (api, adapter) = _api({'/list': (200, _ok(_list))});
      final cubit = GmDashboardCubit(api, clock: () => DateTime(2026, 11, 20));
      await cubit.showCustomer(9, 'ACME');
      expect(adapter.requests.last.queryParameters['customerId'], 9);
      expect(cubit.state.search.label, 'ACME');
      await cubit.close();
    });
  });
}
