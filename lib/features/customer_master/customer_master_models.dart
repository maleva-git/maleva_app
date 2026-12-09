import 'package:intl/intl.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/utils/json_read.dart';

/// The admin Customer tab (change `admin-customer-tab`): the Java customer list row and the two Edit Customer
/// boxes, read with the field names Java sends. Lombok names (`cNumberDisplay`, `sName`, `oPhone`) may arrive
/// lower-cased, so every field is read without case.

dynamic _f(Map<String, dynamic> m, String key) => JsonRead.field(m, key);
String? _s(Map<String, dynamic> m, String key) => JsonRead.stringOrNull(_f(m, key));
int _i(Map<String, dynamic> m, String key) => JsonRead.integer(_f(m, key));
int? _iN(Map<String, dynamic> m, String key) => JsonRead.intOrNull(_f(m, key));
double? _dN(Map<String, dynamic> m, String key) {
  final v = _f(m, key);
  return v == null || '$v'.trim().isEmpty ? null : JsonRead.number(v);
}

/// One currency of what the customer was billed and still has to pay. Currencies are never added together.
class CustomerMoney {
  const CustomerMoney({required this.currency, this.invoiced = 0, this.paid = 0, this.credit = 0, this.stillToPay = 0});

  factory CustomerMoney.fromJson(Map<String, dynamic> m) => CustomerMoney(
        currency: (_s(m, 'currency') ?? ''),
        invoiced: JsonRead.number(_f(m, 'invoiced')),
        paid: JsonRead.number(_f(m, 'paid')),
        credit: JsonRead.number(_f(m, 'credit')),
        stillToPay: JsonRead.number(_f(m, 'stillToPay')),
      );

  final String currency;
  final double invoiced;
  final double paid;
  final double credit;
  final double stillToPay;

  static List<CustomerMoney> list(dynamic raw) => JsonRead.listOfMaps(raw).map(CustomerMoney.fromJson).toList();
}

/// One row of `POST /api/customers/select`.
class CustomerRow {
  const CustomerRow({
    required this.id,
    required this.name,
    this.displayName,
    this.code,
    this.accountCode,
    this.companyCode,
    this.customerType,
    this.currency,
    this.termsName,
    this.paymentRating,
    this.suggestedRating,
    this.blacklisted = false,
    this.blacklistReason,
    this.blacklistedDate,
    this.status,
    this.totalJobs = 0,
    this.shipSpareJobs = 0,
    this.transportJobs = 0,
    this.jobsThisYear = 0,
    this.jobsThisMonth = 0,
    this.lastJobDate,
    this.payments = const [],
    this.unpaidInvoices = 0,
    this.oldestUnpaidDate,
    this.oldestUnpaidDays,
    this.lastPaymentDate,
    this.lastPaymentAmount,
    this.lastPaymentDays,
    this.daysToPay,
    this.paidInvoicesCounted = 0,
    this.mobileNo,
    this.whatsapp,
    this.email,
    this.address = const [],
    this.tinNo,
    this.sstNo,
    this.registrationNo,
    this.msicCode,
    this.ownerName,
    this.ownerPhone,
    this.ownerEmail,
    this.otherName,
    this.otherPhone,
    this.otherEmail,
  });

  factory CustomerRow.fromJson(Map<String, dynamic> m) => CustomerRow(
        id: _i(m, 'id'),
        name: _s(m, 'customerName') ?? _s(m, 'name') ?? '',
        displayName: _s(m, 'displayName'),
        code: _s(m, 'cNumberDisplay'),
        accountCode: _s(m, 'accountCode'),
        companyCode: _s(m, 'companyCode'),
        customerType: _s(m, 'customerType'),
        currency: _s(m, 'sName'),
        termsName: _s(m, 'termsName'),
        paymentRating: _s(m, 'paymentRating'),
        suggestedRating: _s(m, 'suggestedRating'),
        blacklisted: JsonRead.boolean(_f(m, 'blacklisted')),
        blacklistReason: _s(m, 'blacklistReason'),
        blacklistedDate: _s(m, 'blacklistedDate'),
        status: _s(m, 'customerStatus'),
        totalJobs: _i(m, 'totalJobs'),
        shipSpareJobs: _i(m, 'shipSpareJobs'),
        transportJobs: _i(m, 'transportJobs'),
        jobsThisYear: _i(m, 'jobsThisYear'),
        jobsThisMonth: _i(m, 'jobsThisMonth'),
        lastJobDate: _s(m, 'lastJobDate'),
        payments: CustomerMoney.list(_f(m, 'payments')),
        unpaidInvoices: _i(m, 'unpaidInvoices'),
        oldestUnpaidDate: _s(m, 'oldestUnpaidDate'),
        oldestUnpaidDays: _iN(m, 'oldestUnpaidDays'),
        lastPaymentDate: _s(m, 'lastPaymentDate'),
        lastPaymentAmount: _dN(m, 'lastPaymentAmount'),
        lastPaymentDays: _iN(m, 'lastPaymentDays'),
        daysToPay: _iN(m, 'daysToPay'),
        paidInvoicesCounted: _i(m, 'paidInvoicesCounted'),
        mobileNo: _s(m, 'mobileNo'),
        whatsapp: _s(m, 'whatsapp'),
        email: _s(m, 'email'),
        address: [
          for (final k in ['address1', 'address2', 'address3', 'city', 'state', 'zipcode', 'country'])
            if (_s(m, k) != null) _s(m, k)!,
        ],
        // the web form's "Customer Tin" (customerTin) is the TIN used; the older TinNo only when it is empty
        tinNo: _s(m, 'customerTin') ?? _s(m, 'tinNo'),
        sstNo: _s(m, 'sstNo'),
        registrationNo: _s(m, 'registrationNo'),
        msicCode: _s(m, 'msicCode'),
        ownerName: _s(m, 'oName'),
        ownerPhone: _s(m, 'oPhone'),
        ownerEmail: _s(m, 'oEmail'),
        otherName: _s(m, 'aName'),
        otherPhone: _s(m, 'aPhone'),
        otherEmail: _s(m, 'aEmail'),
      );

  final int id;
  final String name;
  final String? displayName;
  final String? code;
  final String? accountCode;
  final String? companyCode;

  /// MY, TR or MYTR (both).
  final String? customerType;

  /// The customer's own currency (SymbolMaster name).
  final String? currency;
  final String? termsName;

  /// GOOD / AVG / BAD chosen by staff; [suggestedRating] is only the suggestion from [daysToPay].
  final String? paymentRating;
  final String? suggestedRating;
  final bool blacklisted;
  final String? blacklistReason;
  final String? blacklistedDate;

  /// NEW / ACTIVE / SLEEPING / LOST / NONE.
  final String? status;
  final int totalJobs;
  final int shipSpareJobs;
  final int transportJobs;
  final int jobsThisYear;
  final int jobsThisMonth;
  final String? lastJobDate;
  final List<CustomerMoney> payments;
  final int unpaidInvoices;
  final String? oldestUnpaidDate;
  final int? oldestUnpaidDays;
  final String? lastPaymentDate;
  final double? lastPaymentAmount;
  final int? lastPaymentDays;
  final int? daysToPay;
  final int paidInvoicesCounted;
  final String? mobileNo;
  final String? whatsapp;
  final String? email;
  final List<String> address;
  final String? tinNo;
  final String? sstNo;
  final String? registrationNo;
  final String? msicCode;
  final String? ownerName;
  final String? ownerPhone;
  final String? ownerEmail;
  final String? otherName;
  final String? otherPhone;
  final String? otherEmail;

  bool get owes => owesMoney(payments);

  /// The biggest amount still to pay in any one currency (for sorting "To pay" only, never shown as a total).
  double get biggestOwed => payments.fold(0.0, (max, m) => m.stillToPay > max ? m.stillToPay : max);
}

/// `GET /api/customers/{id}/job-summary`.
class CustomerJobSummary {
  const CustomerJobSummary({
    this.registeredOn,
    this.totalJobs = 0,
    this.shipSpareJobs = 0,
    this.transportJobs = 0,
    this.cancelledJobs = 0,
    this.openJobs = 0,
    this.jobsThisMonth = 0,
    this.jobsThisYear = 0,
    this.firstJobDate,
    this.lastJobDate,
    this.status,
  });

  factory CustomerJobSummary.fromJson(Map<String, dynamic> m) => CustomerJobSummary(
        registeredOn: _s(m, 'registeredOn'),
        totalJobs: _i(m, 'totalJobs'),
        shipSpareJobs: _i(m, 'shipSpareJobs'),
        transportJobs: _i(m, 'transportJobs'),
        cancelledJobs: _i(m, 'cancelledJobs'),
        openJobs: _i(m, 'openJobs'),
        jobsThisMonth: _i(m, 'jobsThisMonth'),
        jobsThisYear: _i(m, 'jobsThisYear'),
        firstJobDate: _s(m, 'firstJobDate'),
        lastJobDate: _s(m, 'lastJobDate'),
        status: _s(m, 'customerStatus'),
      );

  final String? registeredOn;
  final int totalJobs;
  final int shipSpareJobs;
  final int transportJobs;
  final int cancelledJobs;
  final int openJobs;
  final int jobsThisMonth;
  final int jobsThisYear;
  final String? firstJobDate;
  final String? lastJobDate;
  final String? status;
}

/// `GET /api/customers/{id}/payment-summary`.
class CustomerPaymentSummary {
  const CustomerPaymentSummary({
    this.byCurrency = const [],
    this.unpaidInvoices = 0,
    this.oldestUnpaidDate,
    this.oldestUnpaidDays,
    this.lastPaymentDate,
    this.lastPaymentAmount,
    this.lastPaymentDays,
    this.daysToPay,
    this.paidInvoicesCounted = 0,
    this.suggestedRating,
  });

  factory CustomerPaymentSummary.fromJson(Map<String, dynamic> m) => CustomerPaymentSummary(
        byCurrency: CustomerMoney.list(_f(m, 'byCurrency')),
        unpaidInvoices: _i(m, 'unpaidInvoices'),
        oldestUnpaidDate: _s(m, 'oldestUnpaidDate'),
        oldestUnpaidDays: _iN(m, 'oldestUnpaidDays'),
        lastPaymentDate: _s(m, 'lastPaymentDate'),
        lastPaymentAmount: _dN(m, 'lastPaymentAmount'),
        lastPaymentDays: _iN(m, 'lastPaymentDays'),
        daysToPay: _iN(m, 'daysToPay'),
        paidInvoicesCounted: _i(m, 'paidInvoicesCounted'),
        suggestedRating: _s(m, 'suggestedRating'),
      );

  final List<CustomerMoney> byCurrency;
  final int unpaidInvoices;
  final String? oldestUnpaidDate;
  final int? oldestUnpaidDays;
  final String? lastPaymentDate;
  final double? lastPaymentAmount;
  final int? lastPaymentDays;
  final int? daysToPay;
  final int paidInvoicesCounted;
  final String? suggestedRating;
}

// ── Rules shared with the web customer list (model/customerStatus.ts, model/payments.ts) ──

/// Days to pay up to this is Good (green); up to [averageMaxDays] Average (amber); slower Bad (red).
/// Same numbers as the backend CustomerPaymentRatings.
const int goodMaxDays = 35;
const int averageMaxDays = 60;

/// Oldest unpaid invoice older than this shows red (as the web Payments box).
const int oldUnpaidDays = 90;

String customerStatusLabel(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'NEW' => 'New',
      'ACTIVE' => 'Active',
      'SLEEPING' => 'Sleeping',
      'LOST' => 'Lost',
      'NONE' => 'No jobs',
      _ => '',
    };

String customerStatusHint(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'NEW' => 'First job in the last 90 days',
      'ACTIVE' => 'A job in the last 90 days',
      'SLEEPING' => 'Last job 3 to 12 months ago: worth a call',
      'LOST' => 'No job for more than a year',
      'NONE' => 'Never had a job',
      _ => '',
    };

Tone customerStatusTone(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'NEW' => Tone.blue,
      'ACTIVE' => Tone.green,
      'SLEEPING' => Tone.amber,
      _ => Tone.grey,
    };

/// Green when Good, amber Average, red Bad; grey when not known.
Tone daysToPayTone(int? days) {
  if (days == null) return Tone.grey;
  if (days <= goodMaxDays) return Tone.green;
  return days <= averageMaxDays ? Tone.amber : Tone.red;
}

String ratingLabel(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'GOOD' => 'Good',
      'AVG' || 'AVERAGE' => 'Average',
      'BAD' => 'Bad',
      _ => '',
    };

Tone ratingTone(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'GOOD' => Tone.green,
      'AVG' || 'AVERAGE' => Tone.amber,
      'BAD' => Tone.red,
      _ => Tone.grey,
    };

String customerTypeLabel(String? code) => switch ((code ?? '').trim().toUpperCase()) {
      'MY' => 'MY · Ship spare',
      'TR' => 'TR · Transport',
      'MYTR' => 'MY + TR · Both',
      _ => '',
    };

final NumberFormat _amount = NumberFormat('#,##0.00', 'en_US');

/// "RM 188,303.87", or the amount alone when the currency is not known.
String moneyText(String? currency, double? value) {
  final text = _amount.format(value ?? 0);
  return (currency ?? '').trim().isEmpty ? text : '${currency!.trim()} $text';
}

/// True when anything is still to pay in any currency.
bool owesMoney(List<CustomerMoney> lines) => lines.any((l) => l.stillToPay >= 0.01);

/// One text per currency still to pay ("RM 12,000.00 · SGD 800.00"); "Nothing" when all is paid.
String stillToPayText(List<CustomerMoney> lines) {
  final owed = lines.where((l) => l.stillToPay.abs() >= 0.005).toList();
  return owed.isEmpty ? 'Nothing' : owed.map((l) => moneyText(l.currency, l.stillToPay)).join(' · ');
}

/// One text per currency for a field that is not zero ("—" when all are zero).
String moneyLinesText(List<CustomerMoney> lines, double Function(CustomerMoney) field) {
  final parts = lines.where((l) => field(l).abs() >= 0.005).map((l) => moneyText(l.currency, field(l))).toList();
  return parts.isEmpty ? '—' : parts.join(' · ');
}

/// The currency beside the last payment: the only currency billed, else the customer's own (receipts carry none).
String paymentCurrency(List<CustomerMoney> lines, {String? fallback}) {
  final currencies = lines.map((l) => l.currency).where((c) => c.isNotEmpty).toSet();
  return currencies.length == 1 ? currencies.first : (fallback ?? '');
}

/// yyyy-MM-dd as 20-10-2026 (the web's date look); "—" for none.
String dayText(String? value) {
  final d = value == null ? null : DateTime.tryParse(value);
  return d == null ? '—' : DateFormat('dd-MM-yyyy').format(d);
}

/// "20-10-2026 (17 days ago)".
String dayWithAge(String? date, int? days) {
  if (date == null) return '—';
  if (days == null) return dayText(date);
  return '${dayText(date)} (${days == 0 ? 'today' : days == 1 ? '1 day ago' : '$days days ago'})';
}

/// The filter chips of the Customer tab.
enum CustomerFilter { all, active, sleeping, lost, toPay, blacklist }

extension CustomerFilterText on CustomerFilter {
  String get label => switch (this) {
        CustomerFilter.all => 'All',
        CustomerFilter.active => 'Active',
        CustomerFilter.sleeping => 'Sleeping',
        CustomerFilter.lost => 'Lost',
        CustomerFilter.toPay => 'To pay',
        CustomerFilter.blacklist => 'Black list',
      };
}

/// The customers the tab shows: [filter] and the [search] words (name, short name, code, account code, company
/// code). "Active" includes New customers. "To pay" lists the biggest amount first; the others keep A–Z by name.
List<CustomerRow> filterCustomers(List<CustomerRow> rows, CustomerFilter filter, String search) {
  final words = search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  bool matches(CustomerRow r) {
    if (words.isEmpty) return true;
    final text = [r.name, r.displayName, r.code, r.accountCode, r.companyCode].whereType<String>().join(' ').toLowerCase();
    return words.every(text.contains);
  }

  bool kept(CustomerRow r) {
    final status = (r.status ?? '').toUpperCase();
    return switch (filter) {
      CustomerFilter.all => true,
      CustomerFilter.active => status == 'ACTIVE' || status == 'NEW',
      CustomerFilter.sleeping => status == 'SLEEPING',
      CustomerFilter.lost => status == 'LOST',
      CustomerFilter.toPay => r.owes,
      CustomerFilter.blacklist => r.blacklisted,
    };
  }

  final out = rows.where((r) => kept(r) && matches(r)).toList();
  if (filter == CustomerFilter.toPay) {
    out.sort((a, b) => b.biggestOwed.compareTo(a.biggestOwed));
  } else {
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
  return out;
}

/// How many customers each chip would show (before the search).
Map<CustomerFilter, int> filterCounts(List<CustomerRow> rows) =>
    {for (final f in CustomerFilter.values) f: filterCustomers(rows, f, '').length};
