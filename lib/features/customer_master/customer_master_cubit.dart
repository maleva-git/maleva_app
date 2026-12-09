import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/lookups/customer_api.dart';

import 'customer_master_models.dart';

/// The admin Customer tab (change `admin-customer-tab`): every customer once, filtered on the phone.
class CustomerListState {
  const CustomerListState({
    this.rows = const [],
    this.loading = false,
    this.loaded = false,
    this.error,
    this.filter = CustomerFilter.all,
    this.search = '',
  });

  final List<CustomerRow> rows;
  final bool loading;

  /// The list came back at least once (an empty company shows "No customers", not a spinner).
  final bool loaded;

  /// The server's message when the list could not be loaded.
  final String? error;
  final CustomerFilter filter;
  final String search;

  List<CustomerRow> get shown => filterCustomers(rows, filter, search);
  Map<CustomerFilter, int> get counts => filterCounts(rows);

  CustomerListState copyWith({
    List<CustomerRow>? rows,
    bool? loading,
    bool? loaded,
    String? error,
    bool clearError = false,
    CustomerFilter? filter,
    String? search,
  }) =>
      CustomerListState(
        rows: rows ?? this.rows,
        loading: loading ?? this.loading,
        loaded: loaded ?? this.loaded,
        error: clearError ? null : (error ?? this.error),
        filter: filter ?? this.filter,
        search: search ?? this.search,
      );
}

class CustomerListCubit extends Cubit<CustomerListState> {
  CustomerListCubit(this._api) : super(const CustomerListState());

  final CustomerApi _api;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final rows = (await _api.select()).map(CustomerRow.fromJson).where((r) => r.id > 0).toList();
      if (!isClosed) emit(state.copyWith(rows: rows, loading: false, loaded: true));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer list load');
      if (!isClosed) emit(state.copyWith(loading: false, error: '$e'));
    }
  }

  void setFilter(CustomerFilter filter) => emit(state.copyWith(filter: filter));

  void setSearch(String search) => emit(state.copyWith(search: search));
}

/// One box of the customer page: loading, its data, or the server's message.
class BoxState<T> {
  const BoxState({this.data, this.loading = false, this.error});

  final T? data;
  final bool loading;
  final String? error;
}

class CustomerDetailState {
  const CustomerDetailState({
    this.jobs = const BoxState(loading: true),
    this.payments = const BoxState(loading: true),
  });

  final BoxState<CustomerJobSummary> jobs;
  final BoxState<CustomerPaymentSummary> payments;
}

/// The customer page: the Job details and Payments boxes load on their own, so one failing never hides the other.
class CustomerDetailCubit extends Cubit<CustomerDetailState> {
  CustomerDetailCubit(this._api, this.customerId) : super(const CustomerDetailState());

  final CustomerApi _api;
  final int customerId;

  Future<void> load() => Future.wait([loadJobs(), loadPayments()]);

  Future<void> loadJobs() async {
    emit(CustomerDetailState(jobs: const BoxState(loading: true), payments: state.payments));
    try {
      final jobs = CustomerJobSummary.fromJson(await _api.jobSummary(customerId));
      if (!isClosed) emit(CustomerDetailState(jobs: BoxState(data: jobs), payments: state.payments));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer job summary');
      if (!isClosed) emit(CustomerDetailState(jobs: BoxState(error: '$e'), payments: state.payments));
    }
  }

  Future<void> loadPayments() async {
    emit(CustomerDetailState(jobs: state.jobs, payments: const BoxState(loading: true)));
    try {
      final pay = CustomerPaymentSummary.fromJson(await _api.paymentSummary(customerId));
      if (!isClosed) emit(CustomerDetailState(jobs: state.jobs, payments: BoxState(data: pay)));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer payment summary');
      if (!isClosed) emit(CustomerDetailState(jobs: state.jobs, payments: BoxState(error: '$e')));
    }
  }
}
