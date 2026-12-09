import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_bloc.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_event.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_state.dart';
import 'package:maleva/features/transaction/salesorder/view/view/sale_order_filter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_fonts.dart';

// The simple Sales Order filter (change sale-order-review-before-save, owner 2026-12-05). With SHOTS=1 it also writes
// PNGs: SHOTS=1 flutter test --no-pub --update-goldens test/features/transaction/sale_order_filter_test.dart
final _shots = Platform.environment['SHOTS'] == '1';

class _Bloc extends MockBloc<SalesOrderViewEvent, SalesOrderViewState> implements SalesOrderViewBloc {}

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

final _today = DateTime(2026, 12, 5); // a Saturday

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
    SharedPreferences.setMockInitialValues({});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
  });

  group('date chips', () {
    test('today, this week (Mon-Sun), this month, last month', () {
      expect(presetRange(DatePreset.today, _today), ('2026-12-05', '2026-12-05'));
      expect(presetRange(DatePreset.week, _today), ('2026-11-30', '2026-12-06'));
      expect(presetRange(DatePreset.month, _today), ('2026-12-01', '2026-12-31'));
      expect(presetRange(DatePreset.lastMonth, _today), ('2026-11-01', '2026-11-30'));
      expect(presetRange(DatePreset.lastMonth, DateTime(2026, 1, 10)), ('2025-12-01', '2025-12-31'));
    });

    test('the list shows the range in words', () {
      expect(rangeLabel('2026-12-01', '2026-12-31', _today), 'This month');
      expect(rangeLabel('2026-12-03', '2026-12-10', _today), '03 Dec – 10 Dec 2026');
      expect(rangeLabel('2026-11-15', '2026-11-15', _today), '15 Nov 2026');
    });
  });

  late _Bloc bloc;
  final added = <SalesOrderViewEvent>[];

  SalesOrderViewLoaded loaded({bool mine = true}) => SalesOrderViewLoaded(
      dtpFromDate: '2026-12-05', dtpToDate: '2026-12-05', checkBoxValueLEmp: mine, progress: true,
      txtCustomer: 'DAIKIN MALAYSIA SDN BHD', custId: 9);

  setUp(() {
    added.clear();
    bloc = _Bloc();
    when(() => bloc.state).thenReturn(loaded());
    when(() => bloc.add(any())).thenAnswer((i) => added.add(i.positionalArguments.first as SalesOrderViewEvent));
  });

  setUpAll(() => registerFallbackValue(LoadSalesOrderView()));

  Future<void> show(WidgetTester t, Widget child, {Size size = const Size(390, 860)}) async {
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BlocProvider<SalesOrderViewBloc>.value(value: bloc, child: Scaffold(body: child)),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('This month + ETA (both vessels) + Without clearance -> Show jobs sends those and reloads', (t) async {
    await show(t, Align(alignment: Alignment.bottomCenter, child: SaleOrderFilterSheet(state: loaded(), today: _today)));
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const Key('preset-month')));
    await t.tap(find.byKey(const Key('seg-ETA')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('seg-Both')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('seg-Without')));
    await t.tap(find.byKey(const Key('seg-Without')));
    await t.pump();
    await t.tap(find.byKey(const Key('filter-apply')));
    await t.pump();
    final from = added.whereType<ViewUpdateFromDate>().single.date;
    final to = added.whereType<ViewUpdateToDate>().single.date;
    final radio = added.whereType<ViewUpdateRadio>().single;
    final pickup = added.whereType<ViewUpdateCheckbox>().firstWhere((e) => e.field == 'checkBoxValuePickUp');
    expect([from, to], ['2026-12-01', '2026-12-31']);
    expect([radio.etaVal, radio.etaRadioVal, radio.checkBoxValueETA], ['3', '3', true]);
    expect(pickup.value, isFalse);
    expect(added.whereType<ViewUpdateCls>().single.cls, '2');
    expect(added.last, isA<LoadSalesOrderView>());
  });

  testWidgets('My jobs / Everyone; Reset clears the pickers and goes back to today', (t) async {
    await show(t, Align(alignment: Alignment.bottomCenter, child: SaleOrderFilterSheet(state: loaded(), today: _today)));
    await t.tap(find.byKey(const Key('seg-Everyone')));
    expect(added.whereType<ViewUpdateCheckbox>().last.value, isFalse);
    await t.tap(find.byKey(const Key('filter-reset')));
    await t.pump();
    expect(added.whereType<ViewCustomerCleared>(), hasLength(1));
    expect(added.whereType<ViewStatusCleared>(), hasLength(1));
    expect(find.byKey(const Key('preset-today')), findsOneWidget);
  });

  testWidgets('chips on the list: x removes a filter and reloads; the dates open the filter', (t) async {
    var opened = 0;
    await show(t, ActiveFilterChips(state: loaded(), onOpen: () => opened++, today: _today));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('My jobs'), findsOneWidget);
    // the chip row scrolls sideways: bring the customer chip into view first
    await t.ensureVisible(find.byKey(const Key('active-customer')));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byKey(const Key('active-customer')), matching: find.byTooltip('Remove')));
    await t.pump();
    expect(added.first, isA<ViewCustomerCleared>());
    expect(added.last, isA<LoadSalesOrderView>());
    await t.drag(find.byType(ListView), const Offset(400, 0));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('active-dates')));
    expect(opened, 1);
  });

  testWidgets('fits a small phone', (t) async {
    await show(t, Align(alignment: Alignment.bottomCenter, child: SaleOrderFilterSheet(state: loaded(), today: _today)),
        size: const Size(340, 700));
    expect(t.takeException(), isNull);
  });

  testWidgets('shot: chips on the list', (t) async {
    when(() => bloc.state).thenReturn(loaded());
    await show(
        t,
        Container(
          color: const Color(0xFFF3F6FD),
          padding: const EdgeInsets.only(top: 40),
          alignment: Alignment.topCenter,
          child: ActiveFilterChips(
              state: SalesOrderViewLoaded(
                  dtpFromDate: '2026-12-01', dtpToDate: '2026-12-31', checkBoxValueLEmp: true, progress: true,
                  checkBoxValueETA: true, etaVal: '3', txtCustomer: 'DAIKIN MALAYSIA', custId: 9, txtStatus: 'BOOKED', statusId: 2),
              onOpen: () {},
              today: _today),
        ),
        size: const Size(390, 140));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../visual/shots/sale_order_filter_chips.png'));
  }, skip: !_shots);

  testWidgets('shot: filter sheet', (t) async {
    await show(
        t,
        Container(
            color: const Color(0x99000000),
            alignment: Alignment.bottomCenter,
            child: SaleOrderFilterSheet(state: loaded(), today: _today)));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../visual/shots/sale_order_filter.png'));
  }, skip: !_shots);
}
