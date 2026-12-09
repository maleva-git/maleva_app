// The sale order form's tab bar (change sale-order-review-before-save, owner 2026-12-05 "better and good look").
// Always: the bar fits a small phone with six tabs, shows the badges, and taps switch tabs. With SHOTS=1 it also
// writes PNGs to test/visual/shots/ for checking the look by eye:
//   SHOTS=1 flutter test --no-pub --update-goldens test/visual/sale_order_tabs_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:maleva/features/transaction/salesorder/add/view/sale_order_tab_bar.dart';

import '../support/local_fonts.dart';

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

const _six = [
  SaleOrderTabItem('Job', Icons.work_outline_rounded, mark: TabMark.fix),
  SaleOrderTabItem('Cargo', Icons.inventory_2_outlined, mark: TabMark.done),
  SaleOrderTabItem('Loading', Icons.directions_boat_outlined, mark: TabMark.check),
  SaleOrderTabItem('Off vessel', Icons.anchor_rounded),
  SaleOrderTabItem('Address', Icons.place_outlined, mark: TabMark.done),
  SaleOrderTabItem('Forwarding', Icons.assignment_turned_in_outlined),
];

const _four = [
  SaleOrderTabItem('Job', Icons.work_outline_rounded, mark: TabMark.done),
  SaleOrderTabItem('Cargo', Icons.inventory_2_outlined, mark: TabMark.done),
  SaleOrderTabItem('Address', Icons.place_outlined, mark: TabMark.check),
  SaleOrderTabItem('Forwarding', Icons.assignment_turned_in_outlined),
];

class _Host extends StatefulWidget {
  const _Host(this.items, {this.start = 0});
  final List<SaleOrderTabItem> items;
  final int start;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with TickerProviderStateMixin {
  late final TabController c = TabController(length: widget.items.length, vsync: this, initialIndex: widget.start);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF3F6FD),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Palette.blue700, Palette.blue400])),
          ),
          leading: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          title: const Text('Sales Order', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          bottom: SaleOrderTabBar(controller: c, items: widget.items, onTap: (_) => setState(() {})),
        ),
        body: Center(child: Text('Tab ${c.index + 1}')),
      );
}

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
  });

  Future<void> show(WidgetTester t, List<SaleOrderTabItem> items, Size size, {int start = 0}) async {
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: _Host(items, start: start)));
    await t.pumpAndSettle();
  }

  testWidgets('six tabs fit a 360 wide phone, with their badges', (t) async {
    await show(t, _six, const Size(360, 260));
    expect(t.takeException(), isNull);
    expect(find.text('Forwarding'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-mark-fix')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-mark-check')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-mark-done')), findsNWidgets(2));
    await t.tap(find.text('Address'));
    await t.pumpAndSettle();
    expect(find.text('Tab 5'), findsOneWidget);
  });

  testWidgets('shot: six tabs, 360', (t) async {
    await show(t, _six, const Size(360, 200), start: 3);
    await expectLater(find.byType(_Host), matchesGoldenFile('shots/sale_order_tabs_360.png'));
  }, skip: !_shots);

  testWidgets('shot: six tabs, 412', (t) async {
    await show(t, _six, const Size(412, 200));
    await expectLater(find.byType(_Host), matchesGoldenFile('shots/sale_order_tabs_412.png'));
  }, skip: !_shots);

  testWidgets('shot: transport job, four tabs', (t) async {
    await show(t, _four, const Size(390, 200));
    await expectLater(find.byType(_Host), matchesGoldenFile('shots/sale_order_tabs_tr.png'));
  }, skip: !_shots);
}
