import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/zb_paper/zb_paper_api.dart';
import 'package:maleva/features/zb_paper/zb_paper_sheet.dart';

Map<String, dynamic> answer({List<String> missing = const [], String address = 'ROOM 1201, SHENZHEN'}) => {
      'ready': missing.isEmpty,
      'missing': missing,
      'warnings': ['This address was also used for WAN HAI 613 (MY002606700) — check'],
      'quantitySupported': true,
      'fields': {
        'invoiceNo': 'MY002606818', 'date': '2026-11-24',
        'malevaAddress': ['JALAN PELABUHAN BARAT', 'PULAU INDAH', '42000 PELABUHAN KLANG', 'SELANGOR'],
        'portLabel': 'WEST PORT', 'consignorName': 'MASTER OF HSL KAUAI', 'consignorAddress': address,
        'description': 'SHIP SPARES IN TRANSIT', 'packages': '2 PKGS', 'weightKg': 7.5, 'valueRm': 100.0,
        'currency': 'MYR', 'declaredValue': 100,
      },
    };

class FakeZbPaperApi extends ZbPaperApi {
  FakeZbPaperApi(this.next) : super(Dio(), companyId: () => 6);

  ZbPaperCheck next;
  Object? checkError;
  final List<Map<String, dynamic>> saved = [];
  int printed = 0;

  @override
  Future<ZbPaperCheck> check(int saleOrderId) async {
    if (checkError != null) throw checkError!;
    return next;
  }

  @override
  Future<ZbPaperCheck> saveFields(int saleOrderId, Map<String, dynamic> body) async {
    saved.add(body);
    return next = ZbPaperCheck.fromJava(answer(address: body['consignorAddress'] as String));
  }

  @override
  Future<List<int>> pdf(int saleOrderId) async {
    printed++;
    return '%PDF-1.4'.codeUnits;
  }
}

Future<void> pumpSheet(WidgetTester tester, FakeZbPaperApi api, {List<String>? opened}) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
          body: ZbPaperSheet(
              key: UniqueKey(), // a new sheet each time, so it checks the job again
              saleOrderId: 40, jobNo: 'MY002606818', api: api, openPdf: (bytes, name) async => opened?.add(name)))));
  await tester.pumpAndSettle();
}

/// The ZB paper sheet (change zb-paper-in-app), on a narrow phone.
void main() {
  testWidgets('a ready job shows the port address with WEST PORT, and prints', (tester) async {
    final api = FakeZbPaperApi(ZbPaperCheck.fromJava(answer()));
    final opened = <String>[];
    await pumpSheet(tester, api, opened: opened);

    expect(find.text('ZB paper · MY002606818'), findsOneWidget);
    expect(find.text('Nothing missing'), findsOneWidget);
    expect(find.text('JALAN PELABUHAN BARAT'), findsOneWidget);
    expect(find.text('WEST PORT'), findsOneWidget);
    expect(find.textContaining('also used for WAN HAI 613'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Print ZB paper'));
    await tester.pumpAndSettle();
    expect(api.printed, 1);
    expect(opened, ['ZB-paper-MY002606818.pdf']);
  });

  testWidgets('what is missing stops the print; typing and saving clears it', (tester) async {
    final api = FakeZbPaperApi(ZbPaperCheck.fromJava(answer(missing: ['Consignor address missing'], address: '')));
    await pumpSheet(tester, api);

    expect(find.text('Consignor address missing'), findsOneWidget);
    expect(find.text('Fill in what is missing first'), findsOneWidget);
    await tester.tap(find.text('Print ZB paper'));
    await tester.pump();
    expect(api.printed, 0);

    await tester.enterText(find.widgetWithText(TextField, 'Consignor address'), 'ROOM 9, SINGAPORE');
    await tester.pump();
    await tester.tap(find.text('Save fields'));
    await tester.pumpAndSettle();

    expect(api.saved.single['consignorAddress'], 'ROOM 9, SINGAPORE');
    expect(api.saved.single['packages'], '2 PKGS');
    expect(find.text('ZB paper fields saved'), findsOneWidget);
    expect(find.text('Nothing missing'), findsOneWidget);
    await tester.tap(find.text('Print ZB paper'));
    await tester.pumpAndSettle();
    expect(api.printed, 1);
  });

  testWidgets('a wrong value is said and not saved; a failed check offers Try again', (tester) async {
    final api = FakeZbPaperApi(ZbPaperCheck.fromJava(answer()));
    await pumpSheet(tester, api);
    await tester.enterText(find.widgetWithText(TextField, 'Declared value'), 'abc');
    await tester.pump();
    await tester.tap(find.text('Save fields'));
    await tester.pump();
    expect(find.text('Declared value must be a number'), findsOneWidget);
    expect(api.saved, isEmpty);

    final failing = FakeZbPaperApi(ZbPaperCheck.fromJava(answer()))..checkError = const ApiFailure('Not found');
    await pumpSheet(tester, failing);
    expect(find.text('Not found'), findsOneWidget);
    failing.checkError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing missing'), findsOneWidget);
  });
}
