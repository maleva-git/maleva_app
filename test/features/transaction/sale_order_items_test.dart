import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';
import 'package:maleva/core/vessel_master/vessel_master_api.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_bloc.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_event.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/data/salesorderadd_repository.dart';
import 'package:maleva/features/transaction/salesorder/add/view/item_sheet.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/local_fonts.dart';
import 'sale_order_save_body_test.dart' show form;

// Item lines on the sale order (change sale-order-review-before-save, owner 2026-12-05 "easy to add and remove, like
// the web"). With SHOTS=1 it also writes a PNG of the item card:
//   SHOTS=1 flutter test --no-pub --update-goldens test/features/transaction/sale_order_items_test.dart
final _shots = Platform.environment['SHOTS'] == '1';

class _Context extends Mock implements BuildContext {}

class _SaleOrders extends Mock implements SaleOrderApi {}

class _VesselMasters extends Mock implements VesselMasterApi {}

class _Repository extends Mock implements SalesOrderAddRepository {}

class _Charges extends Mock implements ChargesHintApi {}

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

SaleEditDetailModel _ptw() => SaleEditDetailModel(0, 0, 14, 0, 0, 0, 2, 0, 0, 0, 0, 0, 95, 0, 190, 'PTW', 'PTW', '', 190, 1);

final _rates = ItemRates.listFromJava({
  'enabled': true,
  'items': [
    {
      'itemId': 7, 'receipt': false, 'label': 'This customer, same route', 'weak': false,
      'rates': [
        {'rate': 450, 'uses': 6, 'jobNo': 'MY0026012', 'day': '2026-11-30'},
        {'rate': 430, 'uses': 2, 'jobNo': 'MY0025990', 'day': '2026-10-02'},
      ],
      'quoted': {'rate': 440, 'quotationNo': 'QT-0012', 'line': '1 - 5 PLT'},
    },
  ],
});

void main() {
  setUpAll(() async {
    await installLocalTestFonts();
    if (_shots) await _fonts();
  });

  group('lines in the form', () {
    SalesOrderAddBloc build() =>
        SalesOrderAddBloc(_Context(), _Repository(), saleOrders: _SaleOrders(), vesselMasters: _VesselMasters());
    SalesOrderAddLoaded last(SalesOrderAddBloc b) => b.state as SalesOrderAddLoaded;

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'Save adds a priced line with its product id; the total follows',
      build: build,
      seed: () => form().copyWith(productViewList: [_ptw()], productIds: [14], totalAmount: 190),
      act: (b) => b.add(SaveProductLine(productId: 7, code: 'TR', name: 'TRANSPORT', qty: 2, rate: 450, gst: 6)),
      verify: (b) {
        final s = last(b);
        expect(s.productViewList.map((l) => l.ProductName), ['PTW', 'TRANSPORT']);
        expect(s.productIds, [14, 7]);
        expect(s.productViewList.last.Amount, 954); // 2 x 450 + 6 %
        expect(s.totalAmount, 1144);
        expect(s.txtProductDescription, isEmpty);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'Save on an existing line replaces it',
      build: build,
      seed: () => form().copyWith(productViewList: [_ptw()], productIds: [14], totalAmount: 190),
      act: (b) => b.add(SaveProductLine(index: 0, productId: 14, code: 'PTW', name: 'PTW', qty: 3, rate: 95, gst: 0)),
      verify: (b) {
        expect(last(b).productViewList.single.ItemQty, 3);
        expect(last(b).totalAmount, 285);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'Undo puts a removed line back where it was',
      build: build,
      seed: () => form().copyWith(productViewList: [_ptw()], productIds: [14], totalAmount: 190),
      act: (b) async {
        final line = (b.state as SalesOrderAddLoaded).productViewList.first;
        b.add(RemoveProduct(0));
        await Future<void>.delayed(Duration.zero);
        expect(last(b).productViewList, isEmpty);
        b.add(RestoreProduct(0, line, 14));
      },
      verify: (b) {
        expect(last(b).productViewList.single.ProductName, 'PTW');
        expect(last(b).productIds, [14]);
        expect(last(b).totalAmount, 190);
      },
    );
  });

  group('rate log (as the web, sent after a save)', () {
    late _SaleOrders saleOrders;
    late _Charges charges;

    setUpAll(() => registerFallbackValue(<RateLogItem>[]));

    setUp(() {
      saleOrders = _SaleOrders();
      charges = _Charges();
      when(() => saleOrders.save(any())).thenAnswer((_) async => {'id': 51234});
      when(() => charges.logRates(any(), any())).thenAnswer((_) async {});
    });

    SalesOrderAddBloc build() => SalesOrderAddBloc(_Context(), _Repository(),
        saleOrders: saleOrders, vesselMasters: _VesselMasters(), charges: charges, clock: () => DateTime(2026, 1, 1));

    SalesOrderAddLoaded job() => form().copyWith(
        custId: 5, txtCustomer: 'DAIKIN', jobTypeId: 2, txtJobType: 'IMPORT',
        productViewList: [_ptw()], productIds: [14]);

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'the rates shown and the chip tapped are sent once the job is saved',
      build: build,
      seed: job,
      act: (b) async {
        b.add(RatesShown(_rates.single));
        b.add(RateChosen(7, 1));
        b.add(SaveSalesOrderEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
      },
      verify: (_) {
        final captured = verify(() => charges.logRates(51234, captureAny())).captured.single as List<RateLogItem>;
        final item = captured.single;
        expect(item.toJava(), {
          'itemId': 7, 'level': null, 'weak': false, 'rates': [450.0, 430.0], 'choice': 1, 'quoted': 440.0,
        });
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'nothing shown: nothing is logged',
      build: build,
      seed: job,
      act: (b) async {
        b.add(SaveSalesOrderEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
      },
      verify: (_) => verifyNever(() => charges.logRates(any(), any())),
    );
  });

  test('amount: qty x rate, plus GST %', () {
    expect(itemAmount(2, 450, 0), 900);
    expect(itemAmount(2, 450, 6), 954);
  });

  test('the Java rates are read as sent; switched off gives none', () {
    expect(_rates.single.rates.map((r) => r.rate), [450, 430]);
    expect(_rates.single.quoted!.quotationNo, 'QT-0012');
    expect(ItemRates.listFromJava({'enabled': false, 'items': []}), isEmpty);
  });

  group('the item card', () {
    Future<ItemChoice? Function()> open(WidgetTester t, ItemDraft draft,
        {bool isNew = true, Future<List<ItemRates>> Function()? rates}) async {
      ItemChoice? choice;
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => choice = await showItemSheet(context, draft, isNew: isNew, loadRates: rates),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return () => choice;
    }

    const draft = ItemDraft(productId: 7, code: 'TR', name: 'TRANSPORT', qty: 1, rate: 400);

    testWidgets('the sale rate is filled; + and a rate chip update the amount; Add item returns the line', (t) async {
      final result = await open(t, draft, rates: () async => _rates);
      expect(find.text('400.00'), findsWidgets);
      await t.tap(find.byKey(const Key('item-plus')));
      await t.tap(find.byKey(const Key('item-rate-450.00')));
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.byKey(const Key('item-amount'))).data, '900.00');
      await t.tap(find.byKey(const Key('item-save')));
      await t.pumpAndSettle();
      final save = result() as ItemSave;
      expect([save.draft.qty, save.draft.rate, save.next], [2, 450, false]);
    });

    testWidgets('the chips report which rate was tapped: 1-3 a suggestion, 4 the quoted price', (t) async {
      final taps = <int>[];
      ItemRates? shown;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showItemSheet(context, draft, isNew: true, loadRates: () async => _rates,
                onRatesShown: (r) => shown = r, onRateChosen: (_, c) => taps.add(c)),
            child: const Text('open'),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(shown?.itemId, 7);
      await t.tap(find.byKey(const Key('item-rate-430.00')));
      await t.tap(find.byKey(const Key('item-rate-440.00')));
      expect(taps, [2, 4]);
    });

    testWidgets('Add & next asks for the next product; a saved line can be removed', (t) async {
      final result = await open(t, draft);
      await t.tap(find.byKey(const Key('item-next')));
      await t.pumpAndSettle();
      expect((result() as ItemSave).next, isTrue);

      final edit = await open(t, draft, isNew: false);
      expect(find.byKey(const Key('item-next')), findsNothing);
      await t.tap(find.byKey(const Key('item-remove')));
      await t.pumpAndSettle();
      expect(edit(), isA<ItemRemove>());
    });

    testWidgets('rates that fail to load leave the card usable', (t) async {
      final result = await open(t, draft, rates: () async => throw Exception('offline'));
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('item-save')));
      await t.pumpAndSettle();
      expect(result(), isA<ItemSave>());
    });

    testWidgets('shot: item card', (t) async {
      t.view.physicalSize = const Size(390, 760) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await open(t, const ItemDraft(productId: 7, code: 'TR-3T', name: 'TRANSPORT 3 TONNER', qty: 2, rate: 450),
          rates: () async => _rates);
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../visual/shots/sale_order_item_card.png'));
    }, skip: !_shots);
  });
}
