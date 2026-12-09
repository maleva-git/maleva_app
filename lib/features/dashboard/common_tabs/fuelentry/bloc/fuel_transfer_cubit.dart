import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/fuel/fuel_transfer_api.dart';

/// The driver's fuel transfers of one month plus the form's lists (change ft1-fuel-transfer).
class FuelTransferState {
  const FuelTransferState({
    this.lookups,
    this.rows = const [],
    this.loading = false,
    this.error,
  });

  /// Null until the lists are read (or when they failed).
  final FuelTransferLookups? lookups;
  final List<FuelTransferRow> rows;
  final bool loading;
  final String? error;

  double get litres => rows.fold(0.0, (s, r) => s + r.litres);

  FuelTransferState copyWith({
    FuelTransferLookups? lookups,
    List<FuelTransferRow>? rows,
    bool? loading,
    String? error,
    bool clearError = false,
  }) =>
      FuelTransferState(
        lookups: lookups ?? this.lookups,
        rows: rows ?? this.rows,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
      );
}

class FuelTransferCubit extends Cubit<FuelTransferState> {
  FuelTransferCubit(this._api) : super(const FuelTransferState());

  final FuelTransferApi _api;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  /// Reads the lists (once) and the transfers of [month] (default: the month last shown).
  Future<void> load([DateTime? month]) async {
    if (month != null) _month = DateTime(month.year, month.month);
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final lookups = state.lookups ?? await _api.lookups();
      final list = await _api.list(from: _month, to: DateTime(_month.year, _month.month + 1, 0));
      if (!isClosed) emit(FuelTransferState(lookups: lookups, rows: list.rows));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.toString()));
    }
  }

  /// Saves the transfer; answers the server's refusal, or null when saved (the list reloads).
  Future<String?> save(Map<String, dynamic> body) async {
    try {
      await _api.save(body);
    } catch (e) {
      return e.toString();
    }
    await load();
    return null;
  }

  /// Deletes one transfer; answers the server's refusal, or null when deleted (the list reloads).
  Future<String?> delete(int id) async {
    try {
      await _api.delete(id);
    } catch (e) {
      return e.toString();
    }
    await load();
    return null;
  }
}
