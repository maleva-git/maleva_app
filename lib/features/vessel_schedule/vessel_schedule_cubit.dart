import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/logging/app_logger.dart';

import 'vessel_schedule_api.dart';
import 'vessel_schedule_models.dart';

class VesselScheduleState {
  const VesselScheduleState({
    this.rows = const [],
    this.changes = const [],
    this.loading = false,
    this.loaded = false,
    this.error,
    this.filter = VesselFilter.all,
    this.search = '',
    this.port = '',
    this.etaFrom,
    this.etaTo,
    this.withNear = false,
  });

  final List<VesselRow> rows;

  /// Changed times not marked Seen yet (the whole company's; each says whether it is mine).
  final List<VesselTimeChange> changes;
  final bool loading;
  final bool loaded;
  final String? error;
  final VesselFilter filter;
  final String search;

  /// The port shown; '' = every port. Applied first: the other filters and their counts speak about that port.
  final String port;

  /// The ETA days shown (owner 2026-11-12); null = not used. A vessel the port or a job puts in the days is kept.
  final DateTime? etaFrom;
  final DateTime? etaTo;

  /// Also the vessels whose ETA is only near the days.
  final bool withNear;

  bool get etaRangeOn => etaFrom != null && etaTo != null;
  bool _inRange(VesselRow r) => vesselOfPort(r, port) && vesselInEtaRange(r, etaFrom, etaTo, withNear: withNear);

  /// Vessels of the port whose ETA is only near the days: the tab says how many, so none is missed silently.
  int get nearCount => etaRangeOn
      ? rows.where((r) => vesselOfPort(r, port) && etaRangeReason(r, etaFrom!, etaTo!) == EtaRangeReason.near).length
      : 0;

  /// Why the row is in the days when its own ETA is not; null otherwise.
  EtaRangeReason? rangeNote(VesselRow r) {
    if (!etaRangeOn) return null;
    final reason = etaRangeReason(r, etaFrom!, etaTo!);
    return reason == EtaRangeReason.eta ? null : reason;
  }

  Set<int> get notSeenIds => {for (final c in changes) c.vesselEntryId};
  List<VesselRow> shown(DateTime now) => filterVessels(rows, filter, search, now, notSeenIds, port: port, etaFrom: etaFrom, etaTo: etaTo, withNear: withNear);
  int count(VesselFilter f, DateTime now) =>
      rows.where((r) => _inRange(r) && vesselMatches(r, f, now, notSeenIds)).length;
  List<({String value, String label, int count})> get ports => vesselPortOptions(rows);
  List<TimeChangeGroup> get toSee => groupTimeChanges(changes);

  VesselScheduleState copyWith({
    List<VesselRow>? rows,
    List<VesselTimeChange>? changes,
    bool? loading,
    bool? loaded,
    String? error,
    bool clearError = false,
    VesselFilter? filter,
    String? search,
    String? port,
    DateTime? etaFrom,
    DateTime? etaTo,
    bool clearEtaRange = false,
    bool? withNear,
  }) =>
      VesselScheduleState(
        rows: rows ?? this.rows,
        changes: changes ?? this.changes,
        loading: loading ?? this.loading,
        loaded: loaded ?? this.loaded,
        error: clearError ? null : (error ?? this.error),
        filter: filter ?? this.filter,
        search: search ?? this.search,
        port: port ?? this.port,
        etaFrom: clearEtaRange ? null : (etaFrom ?? this.etaFrom),
        etaTo: clearEtaRange ? null : (etaTo ?? this.etaTo),
        withNear: clearEtaRange ? false : (withNear ?? this.withNear),
      );
}

/// The Vessel Schedule tab (change `vessel-schedule-tab`): the rows and the changed times waiting to be seen.
class VesselScheduleCubit extends Cubit<VesselScheduleState> {
  VesselScheduleCubit(this._api) : super(const VesselScheduleState());

  final VesselScheduleApi _api;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final rows = (await _api.list()).map(VesselRow.fromJson).where((r) => r.id > 0).toList();
      final changes = await _openChanges();
      if (!isClosed) emit(state.copyWith(rows: rows, changes: changes, loading: false, loaded: true));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Vessel schedule load');
      if (!isClosed) emit(state.copyWith(loading: false, error: '$e'));
    }
  }

  /// A failed read of the "not seen" list never hides the vessels.
  Future<List<VesselTimeChange>> _openChanges() async {
    try {
      return (await _api.openTimeChanges()).map(VesselTimeChange.fromJson).where((c) => c.id > 0).toList();
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Vessel time changes load');
      return const [];
    }
  }

  /// Marks my changes seen, then reads the list again. Throws the server's message when it fails.
  Future<void> markSeen(List<int> ids) async {
    await _api.markSeen(ids);
    final changes = await _openChanges();
    if (!isClosed) emit(state.copyWith(changes: changes));
  }

  void setFilter(VesselFilter filter) => emit(state.copyWith(filter: filter));

  void setSearch(String search) => emit(state.copyWith(search: search));

  void setPort(String port) => emit(state.copyWith(port: port));
  void setEtaRange(DateTime from, DateTime to) => emit(state.copyWith(etaFrom: from, etaTo: to, withNear: false));
  void clearEtaRange() => emit(state.copyWith(clearEtaRange: true));
  void setWithNear(bool show) => emit(state.copyWith(withNear: show));
}
