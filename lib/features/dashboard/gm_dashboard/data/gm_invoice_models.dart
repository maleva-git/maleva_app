import 'package:maleva/core/utils/json_read.dart';

/// The GM invoice dashboard, as the shared Java `/api/gm-dashboard/invoices/*` answers it (change
/// `gm-invoice-dashboard`; the web reads the same). Amounts are RM unless named otherwise. Missing numbers read
/// as 0 and missing text as '', so a partial answer never breaks the screen.

class GmTotals {
  const GmTotals({required this.from, required this.to, required this.invoices, required this.amount, required this.customers});

  final DateTime? from;
  final DateTime? to;
  final int invoices;
  final double amount;
  final int customers;

  static const empty = GmTotals(from: null, to: null, invoices: 0, amount: 0, customers: 0);

  factory GmTotals.fromJava(dynamic json) {
    final m = JsonRead.map(json);
    return GmTotals(
      from: JsonRead.date(m['from']),
      to: JsonRead.date(m['to']),
      invoices: JsonRead.integer(m['invoices']),
      amount: JsonRead.number(m['amount']),
      customers: JsonRead.integer(m['customers']),
    );
  }
}

class GmMonthPoint {
  const GmMonthPoint({
    required this.month,
    required this.invoices,
    required this.amount,
    required this.lastYearInvoices,
    required this.lastYearAmount,
  });

  /// 1-12.
  final int month;
  final int invoices;
  final double amount;
  final int lastYearInvoices;
  final double lastYearAmount;

  factory GmMonthPoint.fromJava(Map<String, dynamic> m) => GmMonthPoint(
        month: JsonRead.integer(m['month']),
        invoices: JsonRead.integer(m['invoices']),
        amount: JsonRead.number(m['amount']),
        lastYearInvoices: JsonRead.integer(m['lastYearInvoices']),
        lastYearAmount: JsonRead.number(m['lastYearAmount']),
      );
}

class GmTopCustomer {
  const GmTopCustomer({required this.customerId, required this.customerName, required this.invoices, required this.amount});

  final int customerId;
  final String customerName;
  final int invoices;
  final double amount;

  factory GmTopCustomer.fromJava(Map<String, dynamic> m) => GmTopCustomer(
        customerId: JsonRead.integer(m['customerId']),
        customerName: JsonRead.string(m['customerName']),
        invoices: JsonRead.integer(m['invoices']),
        amount: JsonRead.number(m['amount']),
      );
}

class GmSummary {
  const GmSummary({
    required this.month,
    required this.year,
    required this.thisMonth,
    required this.lastMonth,
    required this.thisYear,
    required this.lastYear,
    required this.months,
    required this.topCustomers,
    required this.topCustomersThisMonth,
  });

  /// yyyy-MM.
  final String month;
  final int year;
  final GmTotals thisMonth;
  final GmTotals lastMonth;
  final GmTotals thisYear;
  final GmTotals lastYear;

  /// January first.
  final List<GmMonthPoint> months;
  final List<GmTopCustomer> topCustomers;
  final List<GmTopCustomer> topCustomersThisMonth;

  factory GmSummary.fromJava(dynamic json) {
    final m = JsonRead.map(json);
    final months = JsonRead.listOfMaps(m['months']).map(GmMonthPoint.fromJava).toList()
      ..sort((a, b) => a.month.compareTo(b.month));
    return GmSummary(
      month: JsonRead.string(m['month']),
      year: JsonRead.integer(m['year']),
      thisMonth: GmTotals.fromJava(m['thisMonth']),
      lastMonth: GmTotals.fromJava(m['lastMonth']),
      thisYear: GmTotals.fromJava(m['thisYear']),
      lastYear: GmTotals.fromJava(m['lastYear']),
      months: months,
      topCustomers: JsonRead.listOfMaps(m['topCustomers']).map(GmTopCustomer.fromJava).toList(),
      topCustomersThisMonth: JsonRead.listOfMaps(m['topCustomersThisMonth']).map(GmTopCustomer.fromJava).toList(),
    );
  }
}

class GmInvoiceRow {
  const GmInvoiceRow({
    required this.id,
    required this.invoiceNo,
    required this.invoiceDate,
    required this.customerId,
    required this.customerName,
    required this.jobNo,
    required this.currency,
    required this.invoiceAmount,
    required this.amount,
  });

  final int id;
  final String invoiceNo;
  final DateTime? invoiceDate;
  final int customerId;
  final String customerName;
  final String jobNo;
  final String currency;

  /// In the invoice's own currency.
  final double invoiceAmount;

  /// RM.
  final double amount;

  factory GmInvoiceRow.fromJava(Map<String, dynamic> m) => GmInvoiceRow(
        id: JsonRead.integer(m['id']),
        invoiceNo: JsonRead.string(m['invoiceNo']),
        invoiceDate: JsonRead.date(m['invoiceDate']),
        customerId: JsonRead.integer(m['customerId']),
        customerName: JsonRead.string(m['customerName']),
        jobNo: JsonRead.string(m['jobNo']),
        currency: JsonRead.string(m['currency']).trim(),
        invoiceAmount: JsonRead.number(m['invoiceAmount']),
        amount: JsonRead.number(m['amount']),
      );
}

class GmInvoiceList {
  const GmInvoiceList({required this.totalInvoices, required this.totalAmount, required this.limit, required this.rows});

  final int totalInvoices;
  final double totalAmount;
  final int limit;

  /// Newest first; at most [limit].
  final List<GmInvoiceRow> rows;

  static const empty = GmInvoiceList(totalInvoices: 0, totalAmount: 0, limit: 0, rows: []);

  factory GmInvoiceList.fromJava(dynamic json) {
    final m = JsonRead.map(json);
    return GmInvoiceList(
      totalInvoices: JsonRead.integer(m['totalInvoices']),
      totalAmount: JsonRead.number(m['totalAmount']),
      limit: JsonRead.integer(m['limit']),
      rows: JsonRead.listOfMaps(m['rows']).map(GmInvoiceRow.fromJava).toList(),
    );
  }
}

class GmCustomerMatch {
  const GmCustomerMatch({required this.customerId, required this.customerName, required this.invoices, required this.amount});

  final int customerId;
  final String customerName;
  final int invoices;
  final double amount;

  static List<GmCustomerMatch> listFromJava(dynamic json) => JsonRead.listOfMaps(json)
      .map((m) => GmCustomerMatch(
            customerId: JsonRead.integer(m['customerId']),
            customerName: JsonRead.string(m['customerName']),
            invoices: JsonRead.integer(m['invoices']),
            amount: JsonRead.number(m['amount']),
          ))
      .toList();
}

/// What the invoice search asks for. Empty text = no filter; a search with no dates looks at every date.
class GmSearch {
  const GmSearch({this.from, this.to, this.invoiceNo = '', this.customer = '', this.customerId, this.label = ''});

  /// Inclusive days.
  final DateTime? from;
  final DateTime? to;
  final String invoiceNo;
  final String customer;
  final int? customerId;

  /// What the list shows, in words ("This month", a customer's name, ...).
  final String label;

  bool get isEmpty => from == null && to == null && invoiceNo.trim().isEmpty && customer.trim().isEmpty && customerId == null;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The query of `GET /api/gm-dashboard/invoices/list`; empty parts are left out.
  Map<String, dynamic> query(int limit) => {
        if (from != null) 'from': _day(from!),
        if (to != null) 'to': _day(to!),
        if (invoiceNo.trim().isNotEmpty) 'invoiceNo': invoiceNo.trim(),
        if (customerId != null) 'customerId': customerId
        else if (customer.trim().isNotEmpty) 'customer': customer.trim(),
        'limit': limit,
      };
}

/// One customer company (records with the same name joined) from `GET /api/gm-dashboard/customers`. Jobs are sale
/// orders. [status]: NEW, GROWING, STEADY, DROPPING, BOOKING_LESS, STOPPED.
class GmCustomerRow {
  const GmCustomerRow({
    required this.customerId,
    required this.name,
    required this.jobsLast365,
    required this.jobsLast90,
    required this.jobsBeforeStop,
    required this.normalPerMonth,
    required this.last90PerMonth,
    required this.changePct,
    required this.lastJobDate,
    required this.daysSinceLastJob,
    required this.status,
    required this.jobTypeDropped,
    required this.handledByName,
  });

  final int customerId;
  final String name;
  final int jobsLast365;
  final int jobsLast90;

  /// Jobs in the year before the last 60 days.
  final int jobsBeforeStop;
  final double normalPerMonth;
  final double last90PerMonth;

  /// % change of the last 90 days against normal; null when there is no normal.
  final double? changePct;
  final DateTime? lastJobDate;
  final int daysSinceLastJob;
  final String status;
  final String jobTypeDropped;
  final String handledByName;

  factory GmCustomerRow.fromJava(Map<String, dynamic> m) => GmCustomerRow(
        customerId: JsonRead.integer(m['customerId']),
        name: JsonRead.string(m['name']).trim(),
        jobsLast365: JsonRead.integer(m['jobsLast365']),
        jobsLast90: JsonRead.integer(m['jobsLast90']),
        jobsBeforeStop: JsonRead.integer(m['jobsBeforeStop']),
        normalPerMonth: JsonRead.number(m['normalPerMonth']),
        last90PerMonth: JsonRead.number(m['last90PerMonth']),
        changePct: m['changePct'] == null ? null : JsonRead.number(m['changePct']),
        lastJobDate: JsonRead.date(m['lastJobDate']),
        daysSinceLastJob: JsonRead.integer(m['daysSinceLastJob']),
        status: JsonRead.string(m['status']),
        jobTypeDropped: JsonRead.string(m['jobTypeDropped']),
        handledByName: JsonRead.string(m['handledByName']),
      );
}

/// Big customers, booking less, stopped, one job only; each list is cut at its limit, the counts count all.
class GmCustomerReport {
  const GmCustomerReport({
    required this.activeCustomers,
    required this.newCustomers,
    required this.bigCount,
    required this.bookingLessCount,
    required this.stoppedCount,
    required this.oneTimeCount,
    required this.big,
    required this.bookingLess,
    required this.stopped,
    required this.oneTime,
  });

  final int activeCustomers;
  final int newCustomers;
  final int bigCount;
  final int bookingLessCount;
  final int stoppedCount;
  final int oneTimeCount;
  final List<GmCustomerRow> big;
  final List<GmCustomerRow> bookingLess;
  final List<GmCustomerRow> stopped;
  final List<GmCustomerRow> oneTime;

  factory GmCustomerReport.fromJava(dynamic json) {
    final m = JsonRead.map(json);
    List<GmCustomerRow> rows(String k) => JsonRead.listOfMaps(m[k]).map(GmCustomerRow.fromJava).toList();
    return GmCustomerReport(
      activeCustomers: JsonRead.integer(m['activeCustomers']),
      newCustomers: JsonRead.integer(m['newCustomers']),
      bigCount: JsonRead.integer(m['bigCount']),
      bookingLessCount: JsonRead.integer(m['bookingLessCount']),
      stoppedCount: JsonRead.integer(m['stoppedCount']),
      oneTimeCount: JsonRead.integer(m['oneTimeCount']),
      big: rows('big'),
      bookingLess: rows('bookingLess'),
      stopped: rows('stopped'),
      oneTime: rows('oneTime'),
    );
  }
}
