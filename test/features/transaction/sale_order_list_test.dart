import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:maleva/features/transaction/salesorder/models/sale_order_master_model.dart';
import 'package:maleva/features/transaction/salesorder/view/view/sale_order_cards.dart';

import '../../support/local_fonts.dart';

// The Sales Order list on a phone (change sale-order-review-before-save, owner 2026-12-05). With SHOTS=1 it also
// writes a PNG: SHOTS=1 flutter test --no-pub --update-goldens test/features/transaction/sale_order_list_test.dart
final _shots = Platform.environment['SHOTS'] == '1';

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

SaleOrderMasterModel job(int id, String no, String customer, String status,
        {String lVessel = '', String eta = '', String oVessel = '', String oeta = '', String pickup = '', String port = '',
        String handler = '', String end = ''}) =>
    SaleOrderMasterModel(id, 1, no, '', '', status, id, '05-12-2026', '', '', customer, 'AHMAD', '', '', '', '', pickup, '',
        eta, '', oeta, '', port, '', oVessel, lVessel, 2, 0,
        EndCustomerName: end, HandledByName: handler);

final _jobs = [
  job(1, 'MY002607602', 'NORBULK SHIPPING UK LTD -700-C059', 'Booked',
      oVessel: 'QINGDAO STAR', oeta: '08-12-2026', pickup: '09-12-2026', port: 'PTP', handler: 'Siti'),
  job(2, 'MY002607588', 'DAIKIN MALAYSIA SDN BHD', 'Waiting for billing',
      lVessel: 'CMA CGM PETRA', eta: '06-12-2026', port: 'Westport', handler: 'Ravi', end: 'DAIKIN APPLIED'),
  job(3, 'MY002607571', 'CIVA LOGISTICS', 'New', handler: 'Mei Ling'),
];

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
  });

  test('search words match order no, customer or vessel in any order', () {
    expect(jobMatches(_jobs[0], 'star norbulk'), isTrue);
    expect(jobMatches(_jobs[1], '7588'), isTrue);
    expect(jobMatches(_jobs[2], 'star'), isFalse);
  });

  test('the colour rule is the table\'s: red with no pickup or ETA, yellow with no pickup', () {
    expect(jobStripColor(_jobs[2]), isNot(jobStripColor(_jobs[0])));
    expect(jobStripColor(_jobs[1]), isNot(jobStripColor(_jobs[2])));
  });

  Future<List<String>> show(WidgetTester t, {Size size = const Size(390, 800)}) async {
    final opened = <String>[];
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFF3F6FD),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          flexibleSpace: Container(
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Palette.blue700, Palette.blue400]))),
          title: const Text('Sales Order', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ),
        body: SaleOrderPhoneList(
          jobs: _jobs,
          onOpen: (j) => opened.add('open ${j.BillNoDisplay}'),
          onDo: (j) => opened.add('do ${j.BillNoDisplay}'),
          onInvoice: (j) => opened.add('invoice ${j.BillNoDisplay}'),
        ),
        floatingActionButton: NewSaleOrderButton(onPressed: () => opened.add('new')),
      ),
    ));
    await t.pumpAndSettle();
    return opened;
  }

  testWidgets('a card per job; search narrows; tap opens; DO, invoice and New work', (t) async {
    final opened = await show(t);
    expect(t.takeException(), isNull);
    expect(find.text('3 jobs'), findsOneWidget);
    expect(find.text('for DAIKIN APPLIED'), findsOneWidget);
    await t.enterText(find.byKey(const Key('job-search')), 'petra');
    await t.pumpAndSettle();
    expect(find.text('1 of 3 jobs'), findsOneWidget);
    await t.tap(find.text('DAIKIN MALAYSIA SDN BHD'));
    await t.tap(find.byKey(const Key('job-do-2')));
    await t.tap(find.byKey(const Key('job-invoice-2')));
    await t.tap(find.byKey(const Key('new-sale-order')));
    expect(opened, ['open MY002607588', 'do MY002607588', 'invoice MY002607588', 'new']);
  });

  testWidgets('fits a small phone', (t) async {
    await show(t, size: const Size(340, 700));
    expect(t.takeException(), isNull);
  });

  testWidgets('shot: phone list', (t) async {
    await show(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../visual/shots/sale_order_list_phone.png'));
  }, skip: !_shots);
}
