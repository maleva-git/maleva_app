import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/features/customer_master/customer_master_cubit.dart';
import 'package:maleva/features/customer_master/customer_master_models.dart';
import 'package:maleva/features/customer_master/customer_master_tab.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements CustomerApi {}

/// A list row as Java writes it (Lombok names lower-cased by Jackson: cnumberDisplay, sname, oname).
Map<String, dynamic> _row(int id, String name,
        {String status = 'ACTIVE', List<Map<String, dynamic>> payments = const [], bool blacklisted = false, int? days}) =>
    {
      'id': id,
      'customerName': name,
      'cnumberDisplay': 'C$id',
      'accountCode': '300-$id',
      'sname': 'RM',
      'customerType': 'MY',
      'customerStatus': status,
      'totalJobs': 436,
      'shipSpareJobs': 400,
      'transportJobs': 36,
      'jobsThisYear': 120,
      'jobsThisMonth': 9,
      'payments': payments,
      'daysToPay': days,
      'paidInvoicesCounted': days == null ? 0 : 12,
      'blacklisted': blacklisted,
      'oname': 'Mr Tan',
      'ophone': '+60 12-345 6789',
    };

Map<String, dynamic> _owe(double amount, {String currency = 'RM'}) =>
    {'currency': currency, 'invoiced': amount + 100, 'paid': 100, 'credit': 0, 'stillToPay': amount};

void main() {
  group('customer row', () {
    test('reads the Java fields, Lombok names in any case', () {
      final r = CustomerRow.fromJson(_row(7, 'BEN LINE', payments: [_owe(1650)], days: 32));
      expect(r.code, 'C7');
      expect(r.currency, 'RM');
      expect(r.ownerName, 'Mr Tan');
      expect(r.ownerPhone, '+60 12-345 6789');
      expect(r.totalJobs, 436);
      expect(r.jobsThisYear, 120);
      expect(r.owes, isTrue);
      expect(r.daysToPay, 32);
    });

    test('a customer with nothing billed owes nothing', () {
      final r = CustomerRow.fromJson(_row(1, 'A'));
      expect(r.owes, isFalse);
      expect(stillToPayText(r.payments), 'Nothing');
    });
  });

  group('rules shared with the web list', () {
    test('status label and tone', () {
      expect(customerStatusLabel('active'), 'Active');
      expect(customerStatusLabel('NONE'), 'No jobs');
      expect(customerStatusTone('SLEEPING'), Tone.amber);
      expect(customerStatusTone('LOST'), Tone.grey);
    });

    test('days to pay: green up to 35, amber up to 60, red slower, grey unknown', () {
      expect(daysToPayTone(35), Tone.green);
      expect(daysToPayTone(36), Tone.amber);
      expect(daysToPayTone(60), Tone.amber);
      expect(daysToPayTone(61), Tone.red);
      expect(daysToPayTone(null), Tone.grey);
    });

    test('currencies are never added together', () {
      final lines = [CustomerMoney.fromJson(_owe(12000)), CustomerMoney.fromJson(_owe(800, currency: 'SGD'))];
      expect(stillToPayText(lines), 'RM 12,000.00 · SGD 800.00');
      expect(paymentCurrency(lines, fallback: 'RM'), 'RM');
      expect(paymentCurrency([lines.first]), 'RM');
    });

    test('dates as the web shows them', () {
      expect(dayText('2026-10-20'), '20-10-2026');
      expect(dayText(null), '—');
      expect(dayWithAge('2026-10-20', 17), '20-10-2026 (17 days ago)');
    });
  });

  group('filters and search', () {
    final rows = [
      CustomerRow.fromJson(_row(1, 'WAN HAI LINES', payments: [_owe(500)])),
      CustomerRow.fromJson(_row(2, 'CEVA LOGISTICS', payments: [_owe(188303.87)])),
      CustomerRow.fromJson(_row(3, 'RAKS', status: 'SLEEPING', blacklisted: true)),
      CustomerRow.fromJson(_row(4, 'OLD CO', status: 'LOST')),
      CustomerRow.fromJson(_row(5, 'FRESH', status: 'NEW')),
    ];

    test('Active includes New; To pay lists the biggest first', () {
      expect(filterCustomers(rows, CustomerFilter.active, '').map((r) => r.id), [2, 5, 1]);
      expect(filterCustomers(rows, CustomerFilter.toPay, '').map((r) => r.id), [2, 1]);
      expect(filterCustomers(rows, CustomerFilter.blacklist, '').map((r) => r.id), [3]);
      expect(filterCounts(rows)[CustomerFilter.all], 5);
    });

    test('search matches every word in name or codes', () {
      expect(filterCustomers(rows, CustomerFilter.all, 'wan lines').map((r) => r.id), [1]);
      expect(filterCustomers(rows, CustomerFilter.all, '300-4').map((r) => r.id), [4]);
    });
  });

  group('cubits', () {
    test('the list keeps the server message when it fails', () async {
      final api = _Api();
      when(api.select).thenThrow(const ApiFailure('Company not allowed'));
      final cubit = CustomerListCubit(api);
      await cubit.load();
      expect(cubit.state.error, 'Company not allowed');
      expect(cubit.state.loaded, isFalse);
    });

    test('one box failing never hides the other', () async {
      final api = _Api();
      when(() => api.jobSummary(7)).thenThrow(const ApiFailure('Customer 7 was not found'));
      when(() => api.paymentSummary(7)).thenAnswer((_) async => {
            'byCurrency': [_owe(1650)],
            'unpaidInvoices': 3,
            'lastPaymentDate': '2026-10-20',
            'lastPaymentAmount': 1650,
            'daysToPay': 32,
            'paidInvoicesCounted': 12,
          });
      final cubit = CustomerDetailCubit(api, 7);
      await cubit.load();
      expect(cubit.state.jobs.error, 'Customer 7 was not found');
      expect(cubit.state.payments.data!.unpaidInvoices, 3);
      expect(cubit.state.payments.data!.lastPaymentAmount, 1650);
    });
  });

  testWidgets('the Customer tab lists customers and filters by chip', (tester) async {
    final api = _Api();
    when(api.select).thenAnswer((_) async => [
          _row(1, 'WAN HAI LINES', payments: [_owe(500)], days: 32),
          _row(2, 'OLD CO', status: 'LOST'),
        ]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CustomerMasterTab(api: api))));
    await tester.pumpAndSettle();

    expect(find.text('WAN HAI LINES'), findsOneWidget);
    expect(find.text('OLD CO'), findsOneWidget);
    expect(find.text('RM 500.00'), findsOneWidget);
    expect(find.text('32 days'), findsOneWidget);

    await tester.tap(find.text('To pay 1'));
    await tester.pumpAndSettle();
    expect(find.text('OLD CO'), findsNothing);
  });
}
