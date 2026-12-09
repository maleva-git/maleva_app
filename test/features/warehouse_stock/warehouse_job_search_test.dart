import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/warehouse_stock/warehouse_job_search.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester) async {
    final sent = <String>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WarehouseJobSearch(onSearch: sent.add))));
    return sent;
  }

  testWidgets('Search sends the cleaned job number', (tester) async {
    final sent = await pump(tester);
    await tester.enterText(find.byKey(const ValueKey('wb-job-search')), '  my002607012 ');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('wb-job-search-go')));
    expect(sent, ['MY002607012']);
  });

  testWidgets('the keyboard search key sends part of a job number', (tester) async {
    final sent = await pump(tester);
    await tester.enterText(find.byKey(const ValueKey('wb-job-search')), '2607012');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(sent, ['2607012']);
  });

  testWidgets('an empty box sends nothing', (tester) async {
    final sent = await pump(tester);
    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('wb-job-search-go')));
    expect(button.onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(sent, isEmpty);
  });
}
