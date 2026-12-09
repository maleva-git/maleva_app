import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_api.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_models.dart';
import 'package:maleva/features/dashboard/gm_dashboard/view/gm_dashboard_page.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/local_fonts.dart';

class _Api extends Mock implements GmInvoiceApi {}

/// The Warehouse tab's answers (owner 2026-12-09): a small board, every port.
class _WarehouseApi extends WarehouseStockApi {
  _WarehouseApi() : super(Dio(), companyId: () => 1);

  int boards = 0;

  @override
  Future<WarehouseBoard> dashboard({String port = ''}) async {
    boards++;
    return WarehouseBoard.fromJava(const {
      'today': '2026-12-09',
      'ports': ['WESTPORT', 'NORTHPORT'],
      'numbers': {'inStoreItems': 12, 'inStorePieces': 40, 'waitingLong': 4, 'missingStockIn': 0},
    });
  }

  @override
  Future<List<WarehouseStockItem>> list(
          {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async =>
      const [];

  @override
  Future<List<WarehouseStockChange>> changes(int id) async => const [];
}

GmSummary _summary() => GmSummary.fromJava({
      'month': '2026-11',
      'year': 2026,
      'thisMonth': {'from': '2026-11-01', 'to': '2026-11-30', 'invoices': 12, 'amount': 3400.5, 'customers': 4},
      'lastMonth': {'from': '2026-10-01', 'to': '2026-10-31', 'invoices': 10, 'amount': 3000, 'customers': 3},
      'thisYear': {'from': '2026-01-01', 'to': '2026-12-31', 'invoices': 120, 'amount': 340000, 'customers': 40},
      'lastYear': {'from': '2025-01-01', 'to': '2025-12-31', 'invoices': 100, 'amount': 300000, 'customers': 38},
      'months': [
        for (var m = 1; m <= 12; m++)
          {'month': m, 'invoices': m, 'amount': m * 1000.0, 'lastYearInvoices': m, 'lastYearAmount': m * 800.0},
      ],
      'topCustomers': [
        {'customerId': 9, 'customerName': 'ACME SHIPPING SDN BHD', 'invoices': 20, 'amount': 90000},
      ],
      'topCustomersThisMonth': [
        {'customerId': 9, 'customerName': 'ACME SHIPPING SDN BHD', 'invoices': 2, 'amount': 900},
      ],
    });

GmInvoiceList _list() => GmInvoiceList.fromJava({
      'totalInvoices': 1,
      'totalAmount': 500,
      'limit': 200,
      'rows': [
        {
          'id': 5,
          'invoiceNo': 'INV000044007',
          'invoiceDate': '2026-11-02',
          'customerId': 9,
          'customerName': 'ACME SHIPPING SDN BHD',
          'jobNo': 'MY002606603',
          'currency': 'USD',
          'invoiceAmount': 120,
          'amount': 500,
        },
      ],
    });

void main() {
  setUpAll(() {
    installLocalTestFonts();
    registerFallbackValue(const GmSearch());
  });

  late _Api api;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'GM'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    api = _Api();
    when(() => api.summary(any())).thenAnswer((_) async => _summary());
    when(() => api.list(any(), limit: any(named: 'limit'))).thenAnswer((_) async => _list());
    when(() => api.customerReport()).thenAnswer((_) async => GmCustomerReport.fromJava({
          'activeCustomers': 40,
          'newCustomers': 4,
          'bigCount': 1,
          'bookingLessCount': 1,
          'stoppedCount': 1,
          'oneTimeCount': 0,
          'big': [
            {'customerId': 9, 'name': 'ACME SHIPPING SDN BHD', 'jobsLast365': 120, 'normalPerMonth': 10, 'last90PerMonth': 11, 'changePct': 10, 'status': 'STEADY', 'handledByName': 'ALI'},
          ],
          'bookingLess': [
            {'customerId': 21, 'name': 'DELTA SHIPPING', 'normalPerMonth': 5.5, 'last90PerMonth': 0.3, 'status': 'BOOKING_LESS', 'jobTypeDropped': 'TR'},
          ],
          'stopped': [
            {'customerId': 31, 'name': 'GAMMA TRADING', 'jobsBeforeStop': 24, 'daysSinceLastJob': 70, 'lastJobDate': '2026-09-11', 'status': 'STOPPED'},
          ],
        }));
    when(() => api.customers(any())).thenAnswer((_) async => const [
          GmCustomerMatch(customerId: 9, customerName: 'ACME SHIPPING SDN BHD', invoices: 20, amount: 90000),
          GmCustomerMatch(customerId: 12, customerName: 'BETA LOGISTICS', invoices: 3, amount: 1200),
        ]);
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: GmDashboardPage(api: api, clock: () => DateTime(2026, 11, 20))));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the month, the four tiles, the chart, top customers and the invoice list on a phone',
      (tester) async {
    await pump(tester, const Size(390, 3200));

    expect(find.text('November 2026'), findsWidgets);
    expect(find.text('THIS MONTH'), findsOneWidget);
    expect(find.text('LAST YEAR'), findsOneWidget);
    expect(find.text('Invoices by month · 2026'), findsOneWidget);
    expect(find.text('Top customers'), findsOneWidget);
    expect(find.text('INV000044007'), findsOneWidget);
    expect(find.text('USD 120.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a tablet too', (tester) async {
    await pump(tester, const Size(1024, 2400));
    expect(find.text('THIS YEAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile lists its period', (tester) async {
    await pump(tester, const Size(390, 3200));
    await tester.tap(find.text('THIS YEAR'));
    await tester.pumpAndSettle();

    final search = verify(() => api.list(captureAny(), limit: any(named: 'limit'))).captured.last as GmSearch;
    expect(search.from, DateTime(2026, 1, 1));
    expect(search.to, DateTime(2026, 12, 31));
  });

  testWidgets('the customer dropdown lists every customer, searches, and lists the picked one', (tester) async {
    await pump(tester, const Size(390, 3200));
    verify(() => api.customers('')).called(1);

    await tester.tap(find.byKey(const Key('gm_customer')));
    await tester.pumpAndSettle();
    expect(find.textContaining('BETA LOGISTICS'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'beta');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('BETA LOGISTICS').last);
    await tester.pumpAndSettle();

    final search = verify(() => api.list(captureAny(), limit: any(named: 'limit'))).captured.last as GmSearch;
    expect(search.customerId, 12);
    expect(search.from, isNull);
  });

  testWidgets('an invoice number searches all dates and fades the dates', (tester) async {
    await pump(tester, const Size(390, 3200));
    expect(find.byKey(const Key('gm_all_dates_note')), findsNothing);

    await tester.enterText(find.byKey(const Key('gm_invoice_no')), 'INV0440');
    await tester.pump();
    expect(find.byKey(const Key('gm_all_dates_note')), findsOneWidget);
    expect(find.text('DATES (NOT USED FOR AN INVOICE NUMBER)'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final search = verify(() => api.list(captureAny(), limit: any(named: 'limit'))).captured.last as GmSearch;
    expect(search.invoiceNo, 'INV0440');
    expect(search.label, contains('all dates'));
  });

  testWidgets('All dates asks from the first year, not this month', (tester) async {
    await pump(tester, const Size(390, 3200));
    await tester.ensureVisible(find.text('All dates'));
    await tester.tap(find.text('All dates'));
    await tester.pumpAndSettle();

    final search = verify(() => api.list(captureAny(), limit: any(named: 'limit'))).captured.last as GmSearch;
    expect(search.from, DateTime(2000));
    expect(search.to, isNull);
  });

  testWidgets('the customers section shows the numbers, switches tabs, and a tap lists the customer', (tester) async {
    await pump(tester, const Size(390, 4200));
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('ACME SHIPPING SDN BHD'), findsWidgets);
    expect(find.text('Handled by ALI'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('gm_customers_stopped')));
    await tester.tap(find.byKey(const Key('gm_customers_stopped')));
    await tester.pumpAndSettle();
    expect(find.text('GAMMA TRADING'), findsOneWidget);
    expect(find.text('70 days quiet'), findsOneWidget);

    await tester.tap(find.text('GAMMA TRADING'));
    await tester.pumpAndSettle();
    final search = verify(() => api.list(captureAny(), limit: any(named: 'limit'))).captured.last as GmSearch;
    expect(search.customerId, 31);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refusal shows the GM-only notice', (tester) async {
    when(() => api.summary(any())).thenThrow(const ApiFailure('Only the GM and Super Admin can open this dashboard', statusCode: 403));
    when(() => api.list(any(), limit: any(named: 'limit')))
        .thenThrow(const ApiFailure('Only the GM and Super Admin can open this dashboard', statusCode: 403));
    await pump(tester, const Size(390, 1200));

    expect(find.text('Only the GM and Super Admin can open this dashboard.'), findsOneWidget);
  });

  testWidgets('the Warehouse tab has Stock in, Stored cargo and the board; Invoices comes back (owner 2026-12-09)',
      (tester) async {
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final warehouse = _WarehouseApi();
    await tester.pumpWidget(MaterialApp(
        home: GmDashboardPage(api: api, clock: () => DateTime(2026, 11, 20), warehouseApi: warehouse)));
    await tester.pumpAndSettle();
    expect(find.text('THIS MONTH'), findsOneWidget);
    expect(warehouse.boards, 0, reason: 'the board is read only when the tab is opened');

    await tester.tap(find.text('Warehouse'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gm_warehouse_tab')), findsOneWidget);
    expect(find.byKey(const Key('warehouse_stock_in')), findsOneWidget);
    expect(find.byKey(const Key('warehouse_stored')), findsOneWidget);
    expect(find.byKey(const Key('warehouse_job_search')), findsOneWidget);
    expect(find.text('THIS MONTH'), findsNothing);
    expect(warehouse.boards, 1);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('warehouse_job_search_go')));
    await tester.pump();
    expect(find.text('Type a job number first.'), findsOneWidget);

    await tester.tap(find.text('Invoices'));
    await tester.pumpAndSettle();
    expect(find.text('THIS MONTH'), findsOneWidget);
  });
}
