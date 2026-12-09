import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_review.dart';
import 'package:maleva/features/transaction/salesorder/add/view/sale_order_review_page.dart';

/// Review before save page (change sale-order-review-before-save): Fix goes back to the box, Save only without stops,
/// and the charges hint is shown when it answers.
void main() {
  const ok = SaveReview([
    ReviewSection('Customer & job', 0, [ReviewRow('Customer', 'DAIKIN', fieldId: 'search_customer')]),
    ReviewSection('Items & charges', 0, [ReviewRow('TRANSPORT', '2 × 450.00 = 900.00', fieldId: kItemsFieldId)]),
  ]);
  const stopped = SaveReview([
    ReviewSection('Dates', 2, [
      ReviewRow('Loading ETA', '03 Dec 2026 09:00',
          level: ReviewLevel.missing, note: kPastNote, fieldId: 'dtpLETAdate', tabIndex: 2, blocks: true),
      ReviewRow('Pickup', '06 Dec 2026 08:00', fieldId: 'dtpPickUpdate', tabIndex: 4),
    ]),
  ]);

  Future<void> open(WidgetTester tester, SaveReview review, {Future<ChargesHint> Function()? hint}) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showSaleOrderReview(context, review, isNew: true, headline: 'DAIKIN · IMPORT', loadHint: hint),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a clean job shows the green banner and saves', (tester) async {
    ReviewChoice? choice;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => choice = await showSaleOrderReview(context, ok, isNew: true, headline: 'DAIKIN'),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Everything looks right.'), findsOneWidget);
    expect(find.text('Save job'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();
    expect(choice, isA<ReviewSave>());
  });

  testWidgets('a past date stops the save: the button is Fix first and opens the date box', (tester) async {
    ReviewChoice? choice;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => choice = await showSaleOrderReview(context, stopped, isNew: true, headline: ''),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Fix first'), findsOneWidget);
    expect(find.text(kPastNote), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();
    expect(choice, isA<ReviewFix>());
    expect((choice as ReviewFix).fieldId, 'dtpLETAdate');
    expect((choice as ReviewFix).tabIndex, 2);
  });

  testWidgets('Fix on a row returns that row\'s box', (tester) async {
    ReviewChoice? choice;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => choice = await showSaleOrderReview(context, stopped, isNew: true, headline: ''),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // only marked rows have Fix
    expect(find.byKey(const Key('review-fix-Pickup')), findsNothing);
    await tester.tap(find.byKey(const Key('review-fix-Loading ETA')));
    await tester.pumpAndSettle();
    expect((choice as ReviewFix).fieldId, 'dtpLETAdate');
  });

  testWidgets('charges usually paid are listed under the items; a failed hint is left off', (tester) async {
    const hint = ChargesHint(enabled: true, comparedJobs: 10, comparedLabel: 'Last 10 IMPORT jobs of DAIKIN', missing: [
      UsualCharge(itemId: 3, name: 'SEAL', jobsWith: 8, jobs: 10, rate: 50, rateMin: 50, rateMax: 50, varies: false),
    ]);
    await open(tester, ok, hint: () async => hint);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review-usual-charges')), findsOneWidget);
    expect(find.text('50.00 · 8/10 jobs'), findsOneWidget);
    expect(find.textContaining('1 thing looks wrong'), findsOneWidget);
  });

  testWidgets('a hint that fails does not show the box', (tester) async {
    await open(tester, ok, hint: () async => throw Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review-usual-charges')), findsNothing);
    expect(find.text('Everything looks right.'), findsOneWidget);
  });

  group('charges hint request and answer', () {
    test('nothing is asked before customer and job type; the request follows the web', () {
      expect(
          ChargesHintRequest.of(jobId: 0, customerId: 0, jobTypeId: 2, lPort: '', oPort: '', origin: '', destination: '',
              vessel: '', saleDate: '', itemIds: const [], weight: '', symbolId: 0),
          isNull);
      final r = ChargesHintRequest.of(jobId: 0, customerId: 5, jobTypeId: 2, lPort: ' ', oPort: 'PTP ', origin: 'PG',
          destination: 'KL', vessel: 'STAR', saleDate: '2026-12-05 00:00:00', itemIds: const [9, 0, 3, 9], weight: '200',
          symbolId: 1)!;
      expect(r.toJava(), {
        'jobId': null, 'customerId': 5, 'jobTypeId': 2, 'port': 'PTP', 'origin': 'PG', 'destination': 'KL',
        'vessel': 'STAR', 'saleDate': '2026-12-05', 'itemIds': [3, 9], 'weight': '200', 'symbolId': 1,
      });
    });

    test('the Java Hint is read as sent', () {
      final h = ChargesHint.fromJava({
        'enabled': true, 'comparedJobs': 12, 'comparedLabel': 'x',
        'missing': [
          {'itemId': 4, 'name': 'GATE', 'jobsWith': 9, 'jobs': 12, 'rate': 40, 'rateMin': 30, 'rateMax': 60, 'varies': true, 'qty': 1},
        ],
      });
      expect(h.enabled, isTrue);
      expect(h.missing.single.name, 'GATE');
      expect(h.missing.single.rateText, '30.00–60.00');
    });
  });
}
