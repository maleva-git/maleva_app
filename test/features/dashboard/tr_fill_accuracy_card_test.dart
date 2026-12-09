import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';
import 'package:maleva/features/dashboard/tr_fill_accuracy/tr_fill_accuracy_card.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements QuotedPricesApi {}

TrReport _report({bool ready = true, int jobs = 20}) => TrReport.fromJava({
      'ready': ready, 'month': '2026-11', 'jobs': jobs, 'right': 18, 'quotationJobs': 5, 'quotationRight': 4,
      'pastJobs': 15, 'pastRight': 14, 'filled': 16, 'filledRight': 15, 'undone': 1, 'shownOnly': 3, 'warnings': 2,
      'warningsQuotedRight': 0, 'warningsBilledRight': 2,
      'worst': [{'route': 'MELAKA TO SINGAPORE', 'truck': '40 FT', 'jobs': 2, 'right': 0}],
    });

/// TR fill accuracy on the Sale Orders tab (cc-04).
void main() {
  final now = DateTime(2026, 11, 24);
  late _Api api;
  setUp(() => api = _Api());

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: TrFillAccuracyCard(api: api, now: now)))));
    await t.pumpAndSettle();
  }

  test('months and percentages', () {
    expect(trMonthOf(0, now: now), '2026-11');
    expect(trMonthOf(-11, now: now), '2025-12');
    expect(trMonthLabel('2026-11'), 'Nov 2026');
    expect(trPct(18, 20), '90%');
    expect(trPct(0, 0), '0%');
  });

  testWidgets('shows the month by source, the out-of-date warnings and the weakest route', (t) async {
    when(() => api.trFillReport(any())).thenAnswer((_) async => _report());
    await pump(t);
    expect(find.textContaining("The rate it gave is the job's rate on 90% of 20 TR jobs"), findsOneWidget);
    expect(find.text('80% of 5'), findsOneWidget);
    expect(find.text('93% of 15'), findsOneWidget);
    expect(find.text('94% of 16'), findsOneWidget);
    expect(find.textContaining('billed rate kept on 2, quoted rate on 0'), findsOneWidget);
    expect(find.text('MELAKA TO SINGAPORE · 40 FT'), findsOneWidget);
    expect(find.text('0/2 right'), findsOneWidget);
    verify(() => api.trFillReport('2026-11')).called(1);
    await t.tap(find.byTooltip('Earlier month'));
    await t.pumpAndSettle();
    verify(() => api.trFillReport('2026-10')).called(1);
    expect(find.text('Oct 2026'), findsOneWidget);
  });

  testWidgets('hidden before cc-04', (t) async {
    when(() => api.trFillReport(any())).thenAnswer((_) async => _report(ready: false));
    await pump(t);
    expect(find.byKey(const Key('tr_fill_accuracy')), findsNothing);
  });

  testWidgets('a month with no TR fill says so', (t) async {
    when(() => api.trFillReport(any())).thenAnswer((_) async => _report(jobs: 0));
    await pump(t);
    expect(find.text('No TR job saved with a fill this month.'), findsOneWidget);
  });
}
