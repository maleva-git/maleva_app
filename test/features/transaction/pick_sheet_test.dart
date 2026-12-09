import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/transaction/salesorder/add/view/pick_sheet.dart';

import '../../support/local_fonts.dart';

// The sale order's customer / job type / status picker: a sheet over the form instead of another page
// (change sale-order-review-before-save, owner 2026-12-05). With SHOTS=1 it also writes PNGs for checking by eye:
//   SHOTS=1 flutter test --no-pub --update-goldens test/features/transaction/pick_sheet_test.dart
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

const _customers = [
  'NORBULK SHIPPING UK LTD -700-C059',
  'DAIKIN MALAYSIA SDN BHD -300-D012',
  'CIVA LOGISTICS -300-C101',
  'PETRONAS CHEMICALS -300-P004',
  'ACME TRADING -300-A001',
  'BETA MARINE -300-B002',
  'GAMMA FREIGHT -300-G003',
  'DELTA PORTS -300-D004',
  'EPSILON SDN BHD -300-E005',
];

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
  });

  test('words match in any order', () {
    expect(pickMatches('NORBULK SHIPPING UK LTD', 'uk nor'), isTrue);
    expect(pickMatches('NORBULK SHIPPING UK LTD', 'nor us'), isFalse);
    expect(pickMatches('ANYTHING', ''), isTrue);
  });

  Future<String? Function()> open(WidgetTester t,
      {List<String> recent = const [], Future<void> Function()? refresh, List<String> Function()? items, String selected = ''}) async {
    String? picked;
    var done = false;
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                picked = await showPickSheet<String>(
                  context,
                  title: 'Customer',
                  searchHint: 'Type the customer name or code',
                  autofocus: true,
                  icon: Icons.business_rounded,
                  options: () => [for (final c in (items ?? () => _customers)()) PickOption(c, c)],
                  refresh: refresh,
                  selected: (c) => c == selected,
                  recent: recent,
                );
                done = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return () => done ? picked : null;
  }

  testWidgets('typing two words narrows the list; a tap picks and closes', (t) async {
    final result = await open(t);
    await t.enterText(find.byKey(const Key('pick-search')), 'uk nor');
    await t.pumpAndSettle();
    expect(find.text('1 FOUND'), findsOneWidget);
    await t.tap(find.text(_customers.first));
    await t.pumpAndSettle();
    expect(result(), _customers.first);
    expect(find.text('Customer'), findsNothing);
  });

  testWidgets('recent customers come first; the current one is ticked', (t) async {
    await open(t, recent: ['CIVA LOGISTICS -300-C101'], selected: 'DAIKIN MALAYSIA SDN BHD -300-D012');
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.byKey(const Key('pick-recent-CIVA LOGISTICS -300-C101')), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('a failed reload keeps the customers already known', (t) async {
    var list = List.of(_customers);
    await open(t, items: () => list, refresh: () async {
      list = [];
      throw Exception('offline');
    });
    expect(t.takeException(), isNull);
    expect(find.text(_customers.first), findsOneWidget);
  });

  testWidgets('shot: customer sheet', (t) async {
    t.view.physicalSize = const Size(390, 760) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await open(t, recent: ['CIVA LOGISTICS -300-C101'], selected: 'NORBULK SHIPPING UK LTD -700-C059');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../visual/shots/sale_order_pick_customer.png'));
  }, skip: !_shots);
}
