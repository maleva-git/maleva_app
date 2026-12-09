// Screenshots of the CEO dashboard tabs at phone size, with sample data, for checking the web look by eye
// (change `ceo-dashboard-web-look`, owner 2026-11-06). Not a pass/fail design test: it writes PNGs to
// test/visual/shots/ when run with
//   SHOTS=1 flutter test --no-pub --update-goldens test/visual/ceo_screens_test.dart
// and also fails on any layout overflow. Runs only with SHOTS=1; else skipped.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/data/ceo_analytics_api.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/data/ceo_analytics_models.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/data/ceo_super_reports_api.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/view/ceo_dashboard_page.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/dashboard/ceo_dashboard/ceo_fixtures.dart';
import '../support/local_fonts.dart';

class _Api extends Mock implements CeoAnalyticsApi {}

class _Reports extends Mock implements CeoSuperReportsApi {}

final _shots = Platform.environment['SHOTS'] == '1';

/// Real Roboto (also served for Inter) and the Material icons, so the shots are readable.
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
  await load('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
  });

  late _Api api;

  void answerKind(String kind, Map<String, dynamic> Function() json) => when(() => api.details(
        kind: kind,
        key: any(named: 'key'),
        fromDate: any(named: 'fromDate'),
        toDate: any(named: 'toDate'),
      )).thenAnswer((_) async => CeoDetails.fromJava(json()));

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'CEO'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    api = _Api();
    when(() => api.overview(fromDate: any(named: 'fromDate'), toDate: any(named: 'toDate')))
        .thenAnswer((_) async => CeoOverview.fromJava(overviewJson()));
    when(() => api.details(
          kind: any(named: 'kind'),
          key: any(named: 'key'),
          fromDate: any(named: 'fromDate'),
          toDate: any(named: 'toDate'),
        )).thenAnswer((_) async => CeoDetails.fromJava(fuelDetailsJson(rows: 5, count: 7, truncated: true)));
    answerKind('SALE_ORDERS', () => saleOrdersJson());
    answerKind('CUSTOMERS', () => customersJson());
    answerKind('SALE_ORDER_EMPLOYEES', () => saleOrderEmployeesJson());
    // sample 12 months, newest first as the server sends them
    const months = ['Oct 2026', 'Sep 2026', 'Aug 2026', 'Jul 2026', 'Jun 2026', 'May 2026', 'Apr 2026', 'Mar 2026',
        'Feb 2026', 'Jan 2026', 'Dec 2025', 'Nov 2025'];
    const amounts = [61000.0, 164000.0, 171000.0, 150000.0, 139000.0, 158000.0, 147000.0, 129000.0, 118000.0,
        124000.0, 133000.0, 121000.0];
    answerKind('SALE_ORDER_MONTHS', () => breakdownJson(
        'SALE_ORDER_MONTHS', [for (var i = 0; i < 12; i++) (i, months[i], 300 - i * 9, amounts[i])]));
    when(() => api.received(fromDate: any(named: 'fromDate'), toDate: any(named: 'toDate'))).thenAnswer((_) async {
      final j = receivedJson();
      j['days'] = [
        for (var d = 1; d <= 16; d++)
          {'date': '2026-10-${d.toString().padLeft(2, '0')}', 'count': d % 4, 'amount': (d % 5 + 1) * 3200.0 + (d % 3) * 1500},
      ];
      return CeoReceived.fromJava(j);
    });
  });

  Future<void> shot(WidgetTester tester, String tab, String file, {String? view, Size size = const Size(390, 1600)}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: CeoDashboardPage(
          api: api, reportsApi: _Reports(), companyId: 6, clock: () => DateTime(2026, 10, 16, 9, 30)),
    ));
    await tester.pumpAndSettle();
    final label = find.descendant(of: find.byKey(const Key('ceo_tab_bar')), matching: find.text(tab));
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await tester.tap(label);
    await tester.pumpAndSettle();
    if (view != null) {
      await tester.tap(find.text(view).first);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(CeoDashboardPage), matchesGoldenFile('shots/$file.png'));
  }

  // the first screen after loading the fonts still draws some text as boxes, so it is drawn once and thrown away
  testWidgets('warm up the fonts', (t) => shot(t, 'Sale Orders', 'ceo_warm_up'), skip: !_shots);
  testWidgets('CEO Sale Orders 12 months',
      (t) => shot(t, 'Sale Orders', 'ceo_sale_orders_year', view: '12 months'), skip: !_shots);
  testWidgets('CEO Sale Orders tablet',
      (t) => shot(t, 'Sale Orders', 'ceo_sale_orders_tablet', size: const Size(834, 1194)), skip: !_shots);
  testWidgets('CEO Sale Orders 12 months tablet',
      (t) => shot(t, 'Sale Orders', 'ceo_sale_orders_year_tablet', view: '12 months', size: const Size(834, 2000)),
      skip: !_shots);
  testWidgets('CEO Cash', (t) => shot(t, 'Cash', 'ceo_cash'), skip: !_shots);
  testWidgets('CEO Money Received', (t) => shot(t, 'Money Received', 'ceo_received'), skip: !_shots);
  testWidgets('CEO Sale Orders', (t) => shot(t, 'Sale Orders', 'ceo_sale_orders'), skip: !_shots);
}
