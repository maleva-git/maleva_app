import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/network/api_failure.dart';

import '../data/gm_invoice_api.dart';
import '../data/gm_invoice_models.dart';

/// The GM dashboard screen: the month's summary (top) and the invoice search (below). A 403 on either part shows
/// the "GM only" notice. Read-only.
class GmDashboardState {
  const GmDashboardState({
    required this.month,
    this.summary,
    this.summaryLoading = false,
    this.summaryError,
    this.forbidden = false,
    this.search = const GmSearch(label: 'This month'),
    this.list = GmInvoiceList.empty,
    this.listLoading = false,
    this.listError,
    this.limit = GmDashboardCubit.pageRows,
    this.customers,
    this.customersLoading = false,
    this.customersError,
  });

  /// The first day of the shown month.
  final DateTime month;
  final GmSummary? summary;
  final bool summaryLoading;
  final String? summaryError;
  final bool forbidden;
  final GmSearch search;
  final GmInvoiceList list;
  final bool listLoading;
  final String? listError;
  final int limit;

  /// Big customers, booking less, stopped, one job only.
  final GmCustomerReport? customers;
  final bool customersLoading;
  final String? customersError;

  bool get canShowMore => list.totalInvoices > list.rows.length && limit < GmDashboardCubit.maxRows;

  GmDashboardState copyWith({
    DateTime? month,
    GmSummary? summary,
    bool? summaryLoading,
    String? summaryError,
    bool clearSummaryError = false,
    bool? forbidden,
    GmSearch? search,
    GmInvoiceList? list,
    bool? listLoading,
    String? listError,
    bool clearListError = false,
    int? limit,
    GmCustomerReport? customers,
    bool? customersLoading,
    String? customersError,
    bool clearCustomersError = false,
  }) =>
      GmDashboardState(
        month: month ?? this.month,
        summary: summary ?? this.summary,
        summaryLoading: summaryLoading ?? this.summaryLoading,
        summaryError: clearSummaryError ? null : (summaryError ?? this.summaryError),
        forbidden: forbidden ?? this.forbidden,
        search: search ?? this.search,
        list: list ?? this.list,
        listLoading: listLoading ?? this.listLoading,
        listError: clearListError ? null : (listError ?? this.listError),
        limit: limit ?? this.limit,
        customers: customers ?? this.customers,
        customersLoading: customersLoading ?? this.customersLoading,
        customersError: clearCustomersError ? null : (customersError ?? this.customersError),
      );
}

class GmDashboardCubit extends Cubit<GmDashboardState> {
  GmDashboardCubit(this._api, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(GmDashboardState(month: _firstOfMonth((clock ?? DateTime.now)())));

  static const pageRows = 200;
  static const maxRows = 500;

  final GmInvoiceApi _api;
  final DateTime Function() _clock;

  /// Answers of older searches are dropped when a newer one was started.
  int _listCall = 0;

  GmInvoiceApi get api => _api;

  static DateTime _firstOfMonth(DateTime d) => DateTime(d.year, d.month);

  static String monthKey(DateTime m) => '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';

  DateTime get thisMonth => _firstOfMonth(_clock());

  bool get canGoNext => state.month.isBefore(thisMonth);

  Future<void> load() async {
    await Future.wait([loadSummary(), search(state.search), loadCustomers()]);
  }

  Future<void> loadCustomers() async {
    emit(state.copyWith(customersLoading: true, clearCustomersError: true));
    try {
      final r = await _api.customerReport();
      if (isClosed) return;
      emit(state.copyWith(customers: r, customersLoading: false));
    } on ApiFailure catch (e) {
      if (isClosed) return;
      emit(state.copyWith(customersLoading: false, customersError: e.message));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(customersLoading: false, customersError: 'The customers could not be read'));
    }
  }

  Future<void> loadSummary() async {
    final month = state.month;
    emit(state.copyWith(summaryLoading: true, clearSummaryError: true));
    try {
      final s = await _api.summary(monthKey(month));
      if (isClosed || state.month != month) return;
      emit(state.copyWith(summary: s, summaryLoading: false));
    } on ApiFailure catch (e) {
      if (isClosed) return;
      emit(state.copyWith(summaryLoading: false, summaryError: e.message, forbidden: e.statusCode == 403 ? true : null));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(summaryLoading: false, summaryError: 'The dashboard could not be read'));
    }
  }

  /// One month back (-1) or forward (+1); never past this month.
  Future<void> moveMonth(int by) async {
    final next = DateTime(state.month.year, state.month.month + by);
    if (next.isAfter(thisMonth)) return;
    emit(state.copyWith(month: next));
    await loadSummary();
  }

  Future<void> search(GmSearch next, {int limit = pageRows}) async {
    final call = ++_listCall;
    emit(state.copyWith(search: next, limit: limit, listLoading: true, clearListError: true));
    try {
      final list = await _api.list(next, limit: limit);
      if (isClosed || call != _listCall) return;
      emit(state.copyWith(list: list, listLoading: false));
    } on ApiFailure catch (e) {
      if (isClosed || call != _listCall) return;
      emit(state.copyWith(listLoading: false, listError: e.message, forbidden: e.statusCode == 403 ? true : null));
    } catch (_) {
      if (isClosed || call != _listCall) return;
      emit(state.copyWith(listLoading: false, listError: 'The invoices could not be read'));
    }
  }

  Future<void> showMore() => search(state.search, limit: maxRows);

  Future<void> showRange(DateTime from, DateTime to, String label) => search(GmSearch(from: from, to: to, label: label));

  Future<void> showMonthOfYear(int year, int month) =>
      showRange(DateTime(year, month), DateTime(year, month + 1, 0), monthKey(DateTime(year, month)));

  Future<void> showCustomer(int customerId, String name) =>
      search(GmSearch(customer: name, customerId: customerId, label: name));
}
