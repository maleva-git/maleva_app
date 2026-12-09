import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';
import 'package:maleva/core/vessel_master/vessel_master_api.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_bloc.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_event.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/tr_quote_fill.dart';
import 'package:maleva/features/transaction/salesorder/add/data/salesorderadd_repository.dart';
import 'package:maleva/features/transaction/salesorder/add/view/tr_quote_note.dart';
import 'package:mocktail/mocktail.dart';

import 'sale_order_save_body_test.dart' show form;

class _Context extends Mock implements BuildContext {}

class _SaleOrders extends Mock implements SaleOrderApi {}

class _VesselMasters extends Mock implements VesselMasterApi {}

class _Repository extends Mock implements SalesOrderAddRepository {}

class _Quoted extends Mock implements QuotedPricesApi {}

const _products = <Map<String, dynamic>>[
  {'id': 63, 'productCode': 'TRANS', 'productName': 'TRANSPORTATION'},
  {'id': 70, 'productCode': 'SEAL', 'productName': 'SEAL AT PTP'},
];

TrFill _fill(double rate, String truck, {int qty = 1}) => TrFill(
    itemId: 63, itemName: 'TRANSPORTATION', qty: qty, rate: rate, lineId: 2, quotationNo: 'QT0111/2026',
    route: 'KLIA TO PTP', line: truck, truck: truck, byWeight: false);

TrFillResult _answer(TrFill? f) => TrFillResult(enabled: true, fill: f, extras: const [
      TrExtra(itemId: 70, itemName: 'SEAL AT PTP', rate: 100, line: 'SEAL AT PTP'),
    ]);

SaleEditDetailModel _line(int id, double qty, double rate, {String code = 'TRANS', String name = 'TRANSPORTATION'}) =>
    SaleEditDetailModel(0, 0, id, 0, 0, 0, qty, 0, 0, 0, 0, 0, rate, 0, qty * rate, code, name, '', qty * rate, 1);

SalesOrderAddLoaded _tr({int editId = 0, List<SaleEditDetailModel> lines = const [], List<int> ids = const []}) =>
    form(editId: editId).copyWith(
      dropdownValue: 'TR', custId: 47, txtCustomer: 'C', jobTypeId: 7, txtOrigin: 'KLIA', txtDestination: 'PTP',
      productViewList: lines, productIds: ids, currencyValue: 1,
    );

/// TR fill from the quotation (change qp1-tr-fill): the web's rules on the app's sale order.
void main() {
  setUpAll(() => registerFallbackValue(const TrFillRequest(billType: 'TR', customerId: 0, jobTypeId: 0, symbolId: 0,
      port: '', origin: '', destination: '', quantity: '', weight: '')));

  group('rules', () {
    test('request only for TR jobs with a customer, a route and a quantity, truck size or weight', () {
      TrFillRequest? of({String bill = 'tr', int cust = 47, String from = 'KLIA', String to = 'PTP', String qty = '2 PKG',
              String truck = '3 Tonner', String kg = ''}) =>
          trFillRequestOf(billType: bill, customerId: cust, jobTypeId: 7, loadedMaster: const {'symbolId': 5},
              lPort: '', oPort: 'PTP', origin: from, destination: to, quantity: qty, truckSize: truck, weight: kg);
      final r = of()!;
      expect(r.toJava(), {
        'billType': 'TR', 'customerId': 47, 'jobTypeId': 7, 'symbolId': 5, 'port': 'PTP', 'origin': 'KLIA',
        'destination': 'PTP', 'quantity': '2 PKG / 3 Tonner', 'weight': '', 'saleOrderId': 0,
      });
      expect(of(bill: 'MY'), isNull);
      expect(of(cust: 0), isNull);
      expect(of(from: '', to: ''), isNull);
      expect(of(qty: '', truck: ''), isNull);
      expect(of(qty: '', truck: '', kg: '2500 KG'), isNotNull);
    });

    test('empty line gets the rate, no line is added, a rate CS typed is kept, our own earlier rate is replaced', () {
      final f = _fill(1300, '3 TON');
      expect(trFillAction([_line(63, 0, 0)], [63], f, null), isA<TrFillSet>().having((a) => a.setQty, 'setQty', true));
      expect(trFillAction([_line(9, 1, 50)], [9], f, null), isA<TrFillAdd>());
      expect(trFillAction([_line(63, 1, 1250)], [63], f, null), isNull);
      expect(trFillAction([_line(63, 1, 1100)], [63], f, const TrApplied(itemId: 63, added: true, rate: 1100, qty: 1)),
          isA<TrFillSet>());
      expect(trFillAction([_line(63, 1, 1300)], [63], f, null), isNull);
    });

    test('a filled line works out its amount; Undo puts the old rate back', () {
      final done = applyTrFill([_line(63, 0, 0)], [63], _fill(1600, '40 FT', qty: 2),
          force: false, last: null, products: _products, currencyValue: 1);
      expect(done.lines.single.ItemQty, 2);
      expect(done.lines.single.SalesRate, 1600);
      expect(done.lines.single.Amount, 3200);
      final back = undoTrFill(done.lines, done.productIds, done.applied!);
      expect(back.lines.single.SalesRate, 0);
      expect(back.lines.single.ItemQty, 0);
    });

    test('reads where the rate comes from', () {
      final r = TrFillResult.fromJava({
        'enabled': true,
        'fill': {
          'itemId': 63, 'itemName': 'TRANSPORTATION', 'qty': 1, 'rate': 450, 'lineId': 0, 'quotationNo': null,
          'route': 'NILAI TO NORTHPORT', 'line': '1 TONNER', 'truck': '1 TON', 'byWeight': false, 'source': 'JOBS',
          'jobs': [{'jobId': 30, 'jobNo': 'TR0030', 'day': '2026-11-10'}, {'jobId': 29, 'jobNo': 'TR0029', 'day': '2026-11-02'}],
          'billedRate': null, 'billedJobs': [],
        },
        'extras': [],
      });
      expect(r.fill!.source, kTrSourceJobs);
      expect(trSourceText(r.fill!), 'the last 2 jobs (TR0030, TR0029) · NILAI TO NORTHPORT · 1 TON');
      expect(r.fill!.billedRate, isNull);
      expect(trSourceText(_fill(1300, '3 TON')), 'quotation QT0111/2026 · KLIA TO PTP · 3 TON');
    });

    test('money and text', () {
      expect(trMoney(1300), '1,300.00');
      expect(trFillText(_fill(1300, '3 TON')), 'TRANSPORTATION 1 × 1,300.00');
      expect(trWhere(_fill(1300, '3 TON')), 'QT0111/2026 · KLIA TO PTP · 3 TON');
    });
  });

  group('sale order form', () {
    late _Repository repository;
    late _Quoted quoted;

    setUp(() {
      repository = _Repository();
      quoted = _Quoted();
      when(() => repository.selectProducts()).thenAnswer((_) async => _products);
      when(() => quoted.trFill(any())).thenAnswer((_) async => _answer(_fill(1300, '3 TON')));
    });

    SalesOrderAddBloc build() => SalesOrderAddBloc(_Context(), repository,
        saleOrders: _SaleOrders(), vesselMasters: _VesselMasters(), quotedPrices: quoted, trQuoteDelay: Duration.zero);
    SalesOrderAddLoaded last(SalesOrderAddBloc b) => b.state as SalesOrderAddLoaded;
    const wait = Duration(milliseconds: 30);

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'new job: typing the truck adds the transport line by itself; Undo takes it out',
      build: build,
      seed: () => _tr(lines: [_line(14, 2, 95, code: 'PTW', name: 'PTW')], ids: [14]),
      act: (b) async {
        b.add(UpdateTextField('txtQuantity', '3 TONNER / 2 PKG'));
        await Future<void>.delayed(wait);
        final s = last(b);
        expect(s.productIds, [14, 63]);
        expect(s.productViewList.last.SalesRate, 1300);
        expect(s.productViewList.last.ProductCode, 'TRANS');
        expect(s.productViewList.first.SalesRate, 95, reason: 'the other line is not touched');
        expect(s.trQuote?.applied?.added, isTrue);
        expect(trLogEntry(s.trQuote), {
          'itemId': 63, 'source': 'QUOTATION', 'quotationNo': 'QT0111/2026', 'route': 'KLIA TO PTP', 'truck': '3 TON',
          'trucks': 1, 'givenRate': 1300.0, 'billedRate': null, 'filledRate': 1300.0, 'action': 'AUTO',
        });
        expect(s.totalAmount, 190 + 1300);
        b.add(TrQuoteUndo());
      },
      wait: wait,
      verify: (b) {
        expect(last(b).productIds, [14]);
        expect(last(b).trQuote?.undone, isTrue);
        expect(trLogEntry(last(b).trQuote)?['action'], 'UNDONE');
        expect(trLogEntry(last(b).trQuote)?['filledRate'], isNull);
        final req = verify(() => quoted.trFill(captureAny())).captured.single as TrFillRequest;
        expect(req.quantity, '3 TONNER / 2 PKG');
        expect(req.customerId, 47);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'truck changed: our filled rate and trucks follow',
      build: build,
      seed: () => _tr(lines: [_line(63, 0, 0)], ids: [63]),
      act: (b) async {
        b.add(UpdateTextField('txtQuantity', '3 TONNER'));
        await Future<void>.delayed(wait);
        expect(last(b).productViewList.single.SalesRate, 1300);
        when(() => quoted.trFill(any())).thenAnswer((_) async => _answer(_fill(1600, '40 FT', qty: 2)));
        b.add(UpdateTextField('txtQuantity', '2X40FT'));
      },
      wait: wait,
      verify: (b) {
        final l = last(b).productViewList.single;
        expect(l.SalesRate, 1600);
        expect(l.ItemQty, 2);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'a rate CS typed is never changed; the note offers Use',
      build: build,
      seed: () => _tr(lines: [_line(63, 1, 1250)], ids: [63]),
      act: (b) => b.add(UpdateTextField('txtQuantity', '3 TONNER')),
      wait: wait,
      verify: (b) {
        expect(last(b).productViewList.single.SalesRate, 1250);
        expect(last(b).trQuote?.applied, isNull);
        expect(trLogEntry(last(b).trQuote)?['action'], 'SHOWN');
        expect(last(b).trQuote?.fill?.rate, 1300);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'saved job: nothing fills by itself; Use sets the quoted rate; an extra is added on a tap',
      build: build,
      seed: () => _tr(editId: 22, lines: [_line(63, 1, 0)], ids: [63]),
      act: (b) async {
        b.add(UpdateTextField('txtQuantity', '3 TONNER'));
        await Future<void>.delayed(wait);
        expect(last(b).productViewList.single.SalesRate, 0);
        b.add(TrQuoteUse());
        await Future<void>.delayed(wait);
        b.add(TrQuoteAddExtra(70, 100, 'SEAL AT PTP'));
      },
      wait: wait,
      verify: (b) {
        expect(last(b).productViewList.first.SalesRate, 1300);
        expect(trLogEntry(last(b).trQuote)?['action'], 'USE');
        expect(last(b).productIds, [63, 70]);
        expect(last(b).productViewList.last.SalesRate, 100);
      },
    );

    blocTest<SalesOrderAddBloc, SalesOrderAddState>(
      'MY job: the quotation is not asked',
      build: build,
      seed: () => _tr().copyWith(dropdownValue: 'MY'),
      act: (b) => b.add(UpdateTextField('txtQuantity', '3 TONNER')),
      wait: wait,
      verify: (_) => verifyNever(() => quoted.trFill(any())),
    );
  });

  testWidgets('a quotation the last jobs were billed differently: the note offers the billed rate', (tester) async {
    double? used;
    final f = TrFill(itemId: 63, itemName: 'TRANSPORTATION', qty: 1, rate: 1400, lineId: 9, quotationNo: 'QT0115/2026',
        route: 'MELAKA TO SINGAPORE', line: '40FT', truck: '40 FT', byWeight: false, billedRate: 1500,
        billedJobs: const [TrJob(jobId: 1, jobNo: 'TR002601815', day: ''), TrJob(jobId: 2, jobNo: 'TR002601811', day: '')]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TrQuoteNoteCard(
          note: TrQuoteNote(key: 'k', fill: f, extras: const [],
              applied: const TrApplied(itemId: 63, added: true, rate: 1400, qty: 1)),
          lines: [_line(63, 1, 1400)],
          productIds: const [63],
          onUndo: () {},
          onUse: ([rate]) => used = rate,
          onAddExtra: (id, rate, name) {},
        ),
      ),
    ));
    expect(find.textContaining('(TR002601815, TR002601811) were billed 1,500.00, not the quoted 1,400.00'), findsOneWidget);
    await tester.tap(find.text('Use 1,500.00'));
    expect(used, 1500);
  });

  testWidgets('the note says what was filled and offers Undo and the extras', (tester) async {
    var undone = 0;
    final added = <int>[];
    final f = _fill(1300, '3 TON');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TrQuoteNoteCard(
          note: TrQuoteNote(key: 'k', fill: f, extras: _answer(f).extras,
              applied: const TrApplied(itemId: 63, added: true, rate: 1300, qty: 1)),
          lines: [_line(63, 1, 1300)],
          productIds: const [63],
          onUndo: () => undone++,
          onUse: ([rate]) {},
          onAddExtra: (id, rate, name) => added.add(id),
        ),
      ),
    ));
    expect(find.textContaining('Filled from quotation QT0111/2026 · KLIA TO PTP · 3 TON: TRANSPORTATION 1 × 1,300.00'),
        findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.tap(find.textContaining('SEAL AT PTP'));
    expect(undone, 1);
    expect(added, [70]);
    expect(find.textContaining('Use '), findsNothing);
  });
}
