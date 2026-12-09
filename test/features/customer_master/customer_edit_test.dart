import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/features/customer_master/customer_edit_form.dart';
import 'package:maleva/features/customer_master/customer_edit_page.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements CustomerApi {}

/// `GET /api/customers/{id}` as Java writes it (Lombok names like oEmail come lower-cased).
Map<String, dynamic> _record() => {
      'id': 176,
      'companyRefId': 6,
      'customerName': 'BEN LINE AGENCIES',
      'displayName': 'BEN LINE',
      'customerType': 'MY',
      'symbolRefid': 3,
      'paymentTermsRefid': 9,
      'paymentRating': null,
      'blacklisted': false,
      'blacklistReason': null,
      'active': 1,
      'mobileNo': '0123456789',
      'email': 'ops@benline.com',
      'oname': 'Mr Tan',
      'oemail': 'tan@benline.com',
      'customerTin': 'C1234567890',
      // fields the app does not show: must go back exactly as read
      'companyCode': '300-B001',
      'updateId': 'QNE-77',
      'password': 'kept',
      'bankName': 'MAYBANK',
      'state': 'SELANGOR',
      'country': 'MY',
      'openingBalance': 1500.5,
      'einvoice': 'Y',
    };

void main() {
  group('edit form', () {
    test('changes only the form fields; everything else goes back as read', () {
      final record = _record();
      final form = CustomerEditForm.fromRecord(record)
        ..paymentRating = 'GOOD'
        ..setText('oEmail', 'boss@benline.com');

      final out = form.applyTo(record);

      expect(out['paymentRating'], 'GOOD');
      expect(out['oemail'], 'boss@benline.com', reason: 'replaced under the spelling Java sent');
      expect(out.containsKey('oEmail'), isFalse);
      for (final k in ['companyCode', 'updateId', 'password', 'bankName', 'state', 'country', 'openingBalance', 'einvoice']) {
        expect(out[k], record[k], reason: k);
      }
      expect(out['companyRefId'], 6);
      expect(out['symbolRefid'], 3);
      expect(out['active'], 1);
    });

    test('black list: reason kept when ticked, cleared when not', () {
      final form = CustomerEditForm.fromRecord(_record())
        ..blacklisted = true
        ..setText('blacklistReason', '  Bad debt 2025 ');
      expect(form.applyTo(_record())['blacklistReason'], 'Bad debt 2025');
      expect(form.applyTo(_record())['blacklisted'], isTrue);

      form.blacklisted = false;
      expect(form.applyTo(_record())['blacklistReason'], isNull);
    });

    test('same checks as the web: name, display name, reason, e-mail', () {
      final form = CustomerEditForm.fromRecord(_record())
        ..setText('customerName', '  ')
        ..setText('displayName', 'x' * 501)
        ..blacklisted = true
        ..setText('blacklistReason', 'r' * 301)
        ..setText('email', 'not-an-email');
      expect(form.validate().keys, containsAll(['customerName', 'displayName', 'blacklistReason', 'email']));
      expect(CustomerEditForm.fromRecord(_record()).validate(), isEmpty);
    });

    test('a stored "average" rating reads as AVG', () {
      final form = CustomerEditForm.fromRecord({..._record(), 'paymentRating': 'average'});
      expect(form.paymentRating, 'AVG');
    });
  });

  group('edit page', () {
    late _Api api;
    setUp(() {
      api = _Api();
      when(() => api.get(176)).thenAnswer((_) async => _record());
      when(api.currencies).thenAnswer((_) async => [(id: 3, name: 'RM'), (id: 4, name: 'SGD')]);
      when(api.paymentTerms).thenAnswer((_) async => [(id: 9, name: '30 DAYS')]);
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => CustomerEditPage(customerId: 176, api: api, suggestedRating: 'AVG'))),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('Use it fills the rating; Save sends the whole record and closes', (tester) async {
      when(() => api.update(176, any())).thenAnswer((_) async => _record());
      await open(tester);

      expect(find.text('BEN LINE AGENCIES'), findsOneWidget);
      await tester.tap(find.text('Use it'));
      await tester.pumpAndSettle();
      expect(find.text('Use it'), findsNothing);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final sent = verify(() => api.update(176, captureAny())).captured.single as Map<String, dynamic>;
      expect(sent['paymentRating'], 'AVG');
      expect(sent['updateId'], 'QNE-77');
      expect(find.text('Edit customer'), findsNothing);
    });

    testWidgets('a refused save keeps the form and shows the server message', (tester) async {
      when(() => api.update(176, any())).thenThrow(const ApiFailure('Payment term 9 is not active for this company'));
      await open(tester);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Edit customer'), findsOneWidget);
      expect(find.textContaining('Payment term 9 is not active'), findsOneWidget);
    });

    testWidgets('a blank name is refused before anything is sent', (tester) async {
      await open(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Customer name *'), '');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Enter customer name'), findsOneWidget);
      verifyNever(() => api.update(any(), any()));
    });
  });
}
