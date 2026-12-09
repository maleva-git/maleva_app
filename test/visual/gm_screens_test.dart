// Screenshots of the GM dashboard at phone and tablet size, with sample data, for checking the look by eye
// (change `gm-invoice-dashboard`). Not a pass/fail design test: it writes PNGs to test/visual/shots/ when run with
//   SHOTS=1 flutter test --no-pub --update-goldens test/visual/gm_screens_test.dart
// and also fails on any layout overflow. Runs only with SHOTS=1; else skipped.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_api.dart';
import 'package:maleva/features/dashboard/gm_dashboard/data/gm_invoice_models.dart';
import 'package:maleva/features/dashboard/gm_dashboard/view/gm_dashboard_page.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/local_fonts.dart';

class _Api extends Mock implements GmInvoiceApi {}

final _shots = Platform.environment['SHOTS'] == '1';

/// Real Roboto (also served for Inter and Lato) and the Material icons, so the shots are readable.
Future<void> _fonts() async {
  final material = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      if (File(f).existsSync()) loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
    }
    await loader.load();
  }

  final roboto = ['Regular', 'Medium', 'Bold', 'Black'].map((w) => '$material/Roboto-$w.ttf').toList();
  await load('Roboto', roboto);
  await load('Inter', roboto);
  await load('Lato', roboto);
  await load('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

GmSummary _summary() => GmSummary.fromJava({
      'month': '2026-11',
      'year': 2026,
      'thisMonth': {'from': '2026-11-01', 'to': '2026-11-30', 'invoices': 214, 'amount': 486320.55, 'customers': 63},
      'lastMonth': {'from': '2026-10-01', 'to': '2026-10-31', 'invoices': 241, 'amount': 512870.10, 'customers': 70},
      'thisYear': {'from': '2026-01-01', 'to': '2026-12-31', 'invoices': 2488, 'amount': 5632110.0, 'customers': 212},
      'lastYear': {'from': '2025-01-01', 'to': '2025-12-31', 'invoices': 2310, 'amount': 5120330.0, 'customers': 198},
      'months': [
        for (var m = 1; m <= 12; m++)
          {
            'month': m,
            'invoices': m <= 11 ? 200 + (m * 7) % 40 : 0,
            'amount': m <= 11 ? 420000.0 + (m * 37000) % 110000 : 0,
            'lastYearInvoices': 190 + (m * 5) % 30,
            'lastYearAmount': 400000.0 + (m * 29000) % 90000,
          },
      ],
      'topCustomers': [
        for (var i = 0; i < 10; i++)
          {'customerId': i + 1, 'customerName': _names[i], 'invoices': 180 - i * 14, 'amount': 820000.0 - i * 61000},
      ],
      'topCustomersThisMonth': [
        for (var i = 0; i < 10; i++)
          {'customerId': i + 1, 'customerName': _names[i], 'invoices': 18 - i, 'amount': 72000.0 - i * 5300},
      ],
    });

const _names = [
  'DAIKIN MALAYSIA SALES & SERVICE SDN BHD',
  'CIVA LOGISTICS SDN BHD',
  'FUJI XEROX ASIA PACIFIC PTE LTD',
  'PANASONIC APPLIANCES AIR-CONDITIONING',
  'WESTPORTS MALAYSIA SDN BHD',
  'KERRY LOGISTICS (MALAYSIA) SDN BHD',
  'SCHENKER LOGISTICS MALAYSIA',
  'KUEHNE + NAGEL SDN BHD',
  'DHL GLOBAL FORWARDING (M) SDN BHD',
  'YUSEN LOGISTICS MALAYSIA',
];

GmCustomerReport _customers() => GmCustomerReport.fromJava({
      'asOf': '2026-11-24',
      'activeCustomers': 148,
      'newCustomers': 12,
      'bigCount': 212,
      'bookingLessCount': 9,
      'stoppedCount': 14,
      'oneTimeCount': 37,
      'big': [
        for (var i = 0; i < 10; i++)
          {
            'customerId': i + 1,
            'name': _names[i],
            'jobsLast365': 420 - i * 31,
            'normalPerMonth': 35.0 - i * 2.6,
            'last90PerMonth': 35.0 - i * 2.6 + [4, -2, 1, -16, 0, 9, -1, -20, 3, 0][i],
            'changePct': [11.4, -6.1, 3.0, -51.2, 0.0, 38.5, -3.4, -66.1, 11.5, 0.0][i],
            'status': ['STEADY', 'STEADY', 'STEADY', 'BOOKING_LESS', 'STEADY', 'GROWING', 'STEADY', 'DROPPING', 'STEADY', 'NEW'][i],
            'handledByName': ['PRIYA', 'ALI', '', 'MEI LING', 'ALI', 'PRIYA', '', 'RAJ', 'ALI', ''][i],
          },
      ],
      'bookingLess': [
        {'customerId': 4, 'name': _names[3], 'normalPerMonth': 27.2, 'last90PerMonth': 11.2, 'status': 'BOOKING_LESS', 'jobTypeDropped': 'IMPORT FCL', 'lastJobDate': '2026-11-18', 'handledByName': 'MEI LING'},
        {'customerId': 21, 'name': 'SINAR JAYA FREIGHT SDN BHD', 'normalPerMonth': 6.4, 'last90PerMonth': 1.0, 'status': 'BOOKING_LESS', 'jobTypeDropped': 'TR', 'lastJobDate': '2026-10-30', 'handledByName': 'RAJ'},
      ],
      'stopped': [
        {'customerId': 31, 'name': 'GAMMA TRADING SDN BHD', 'jobsBeforeStop': 48, 'normalPerMonth': 3.9, 'daysSinceLastJob': 74, 'lastJobDate': '2026-09-11', 'status': 'STOPPED', 'handledByName': 'ALI'},
        {'customerId': 32, 'name': 'OCEANIC PROJECT CARGO', 'jobsBeforeStop': 22, 'normalPerMonth': 1.8, 'daysSinceLastJob': 131, 'lastJobDate': '2026-07-16', 'status': 'STOPPED'},
      ],
      'oneTime': [
        {'customerId': 41, 'name': 'BRIGHT STAR ELECTRONICS', 'daysSinceLastJob': 41, 'lastJobDate': '2026-10-14', 'status': 'STOPPED'},
      ],
    });

GmInvoiceList _list() => GmInvoiceList.fromJava({
      'totalInvoices': 214,
      'totalAmount': 486320.55,
      'limit': 200,
      'rows': [
        for (var i = 0; i < 4; i++)
          {
            'id': 100 + i,
            'invoiceNo': 'INV0000440${10 + i}',
            'invoiceDate': '2026-11-${(20 - i).toString().padLeft(2, '0')}',
            'customerId': i + 1,
            'customerName': _names[i],
            'jobNo': 'MY0026066${10 + i}',
            'currency': i == 2 ? 'USD' : 'RM',
            'invoiceAmount': 2850.4 + i * 1200,
            'amount': i == 2 ? 15602.1 : 2850.4 + i * 1200,
          },
      ],
    });

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    registerFallbackValue(const GmSearch());
    if (_shots) await _fonts();
  });

  late _Api api;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'GM'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    api = _Api();
    when(() => api.summary(any())).thenAnswer((_) async => _summary());
    when(() => api.customerReport()).thenAnswer((_) async => _customers());
    when(() => api.customers(any())).thenAnswer((_) async => const []);
    when(() => api.list(any(), limit: any(named: 'limit'))).thenAnswer((_) async => _list());
  });

  Future<void> shot(WidgetTester tester, String file, {Size size = const Size(390, 4800), String? tab}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: GmDashboardPage(api: api, clock: () => DateTime(2026, 11, 24, 9, 30)),
    ));
    await tester.pumpAndSettle();
    if (tab != null) {
      await tester.ensureVisible(find.byKey(Key('gm_customers_$tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('gm_customers_$tab')));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(GmDashboardPage), matchesGoldenFile('shots/$file.png'));
  }

  // the first screen after loading the fonts still draws some text as boxes, so it is drawn once and thrown away
  testWidgets('warm up the fonts', (t) => shot(t, 'gm_warm_up'), skip: !_shots);
  testWidgets('GM dashboard phone', (t) => shot(t, 'gm_phone'), skip: !_shots);
  testWidgets('GM customers stopped', (t) => shot(t, 'gm_phone_stopped', tab: 'stopped'), skip: !_shots);
  testWidgets('GM dashboard tablet', (t) => shot(t, 'gm_tablet', size: const Size(834, 3600)), skip: !_shots);
}
