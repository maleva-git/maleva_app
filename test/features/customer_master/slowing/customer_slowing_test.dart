import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/customer_master/slowing/customer_slowing_page.dart';
import 'package:maleva/features/customer_master/slowing/slowing_models.dart';
import 'package:maleva/features/customer_master/slowing/slowing_route.dart';
import 'package:maleva/features/mail_monitor/mine/push_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/local_fonts.dart';

/// The Java `GET /api/customer-slowing` Data1, as it is sent.
Map<String, dynamic> javaPage() => {
      'asOf': '2026-11-04',
      'scored': 105,
      'slowingCount': 2,
      'missingPerMonth': 10.4,
      'rows': [
        {
          'customerId': 470, 'customerIds': [470, 471], 'name': 'INCHCAPE SHIPPING SERVICES SDN BHD', 'level': 'HIGH',
          'normalPerMonth': 9.4, 'last3MonthsPerMonth': 0.0, 'missingPerMonth': 9.4, 'jobsLast28Days': 0,
          'daysSinceLastJob': 106, 'lastJobDate': '2026-07-21', 'jobTypeDropped': 'OFF LAND TRANSPORT ',
          'handledById': 12, 'handledByName': 'AMIN',
        },
        {
          'customerId': 480, 'customerIds': [480], 'name': 'SEATIME MARINE SDN BHD', 'level': 'LOW',
          'normalPerMonth': 1.3, 'last3MonthsPerMonth': 0.7, 'missingPerMonth': 0.6, 'jobsLast28Days': 0,
          'daysSinceLastJob': 83, 'lastJobDate': '2026-08-13', 'jobTypeDropped': null,
          'handledById': null, 'handledByName': null,
        },
      ],
    };

class _FakeApi extends CustomerApi {
  _FakeApi() : super(Dio(), companyId: () => 6);

  @override
  Future<Map<String, dynamic>> slowing() async => javaPage();
}

void main() {
  setUpAll(installLocalTestFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'CEO'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
  });

  test('reads the Java page as it is', () {
    final p = SlowingPage.fromJava(javaPage());
    expect(p.scored, 105);
    expect(p.rows, hasLength(2));
    final c = p.rows.first;
    expect(c.level, SlowingLevel.high);
    expect(c.customerIds, [470, 471]);
    expect(c.jobTypeDropped, 'OFF LAND TRANSPORT');
    expect(paceText(c), 'Normal 9.4 → 0.0 a month');
    expect(dayText(c.lastJobDate), '21/07/2026');
    expect(slowingSummary(p), '2 customers booking less · 10.4 jobs a month missing');
    expect(rowsAt(p.rows, SlowingLevel.low).single.name, 'SEATIME MARINE SDN BHD');
  });

  test('the Monday notice and its push open the page', () {
    expect(customerSlowingRoute('CUSTOMER_SLOWING'), customerSlowingPath);
    expect(customerSlowingRoute('FLEET_FUEL_CHECK'), isNull);
    expect(routeForPush({'type': 'CUSTOMER_SLOWING', 'link': '/customers/slowing'}), customerSlowingPath);
    expect(routeForPayload('CUSTOMER_SLOWING'), customerSlowingPath);
  });

  testWidgets('lists the customers and filters by level', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CustomerSlowingPage(api: _FakeApi())));
    await tester.pumpAndSettle();
    expect(find.text('2 customers booking less · 10.4 jobs a month missing'), findsOneWidget);
    expect(find.text('INCHCAPE SHIPPING SERVICES SDN BHD'), findsOneWidget);
    expect(find.text('Handled by: AMIN'), findsOneWidget);
    expect(find.text('Handled by: Not set'), findsOneWidget);
    await tester.tap(find.text('LOW (1)'));
    await tester.pumpAndSettle();
    expect(find.text('INCHCAPE SHIPPING SERVICES SDN BHD'), findsNothing);
    expect(find.text('SEATIME MARINE SDN BHD'), findsOneWidget);
  });
}
