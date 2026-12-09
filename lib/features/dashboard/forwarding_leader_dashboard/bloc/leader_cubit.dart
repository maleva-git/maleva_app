import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';
import 'package:maleva/core/network/api_failure.dart';

import '../models/day_range.dart';

class LeaderState {
  const LeaderState({required this.range, this.loading = false, this.data, this.error});

  final DayRange range;
  final bool loading;
  final LeaderDashboard? data;
  final String? error;

  LeaderState copyWith({DayRange? range, bool? loading, LeaderDashboard? data, String? error, bool clearError = false}) =>
      LeaderState(range: range ?? this.range, loading: loading ?? this.loading, data: data ?? this.data,
          error: clearError ? null : error ?? this.error);
}

/// The leader's overview for the days chosen. A range seen in the last minute shows at once (no call); otherwise the old
/// numbers stay on screen while the new ones load (owner 2026-11-03: "make it faster").
class LeaderCubit extends Cubit<LeaderState> {
  LeaderCubit(this._api, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(LeaderState(range: DayRange.preset(RangePreset.month, (clock ?? DateTime.now)())));

  final LeaderApi _api;
  final DateTime Function() _clock;
  final Map<DayRange, (DateTime, LeaderDashboard)> _cache = {};

  static const fresh = Duration(minutes: 1);

  Future<void> setRange(DayRange r) {
    emit(state.copyWith(range: r, clearError: true));
    return load();
  }

  Future<void> load({bool force = false}) async {
    final r = state.range;
    final hit = _cache[r];
    if (!force && hit != null && _clock().difference(hit.$1) < fresh) {
      emit(state.copyWith(data: hit.$2, loading: false, clearError: true));
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final d = await _api.dashboard(r.fromText, r.toText);
      _cache[r] = (_clock(), d);
      if (state.range == r) emit(state.copyWith(data: d, loading: false));
    } on ApiFailure catch (e) {
      if (state.range == r) emit(state.copyWith(loading: false, error: e.message));
    } catch (_) {
      if (state.range == r) emit(state.copyWith(loading: false, error: 'Could not load. Pull to try again.'));
    }
  }
}

class ReleaseState {
  const ReleaseState({required this.range, this.agentId, this.onlyMissing = true, this.loading = false, this.data, this.error});

  final DayRange range;

  /// null = every agent, 0 = forms with no agent found.
  final int? agentId;
  final bool onlyMissing, loading;
  final ReleaseReport? data;
  final String? error;
}

/// Release no check: each form the customs Excel keyed, who has to key its release no.
class ReleaseCheckCubit extends Cubit<ReleaseState> {
  ReleaseCheckCubit(this._api, {DateTime Function()? clock})
      : super(ReleaseState(range: DayRange.preset(RangePreset.month, (clock ?? DateTime.now)())));

  final LeaderApi _api;

  Future<void> setRange(DayRange r) => _go(ReleaseState(range: r, agentId: state.agentId, onlyMissing: state.onlyMissing, data: state.data));

  Future<void> setAgent(int? agentId) =>
      _go(ReleaseState(range: state.range, agentId: agentId, onlyMissing: state.onlyMissing, data: state.data));

  Future<void> setOnlyMissing(bool v) => _go(ReleaseState(range: state.range, agentId: state.agentId, onlyMissing: v, data: state.data));

  Future<void> load() => _go(state);

  Future<void> _go(ReleaseState s) async {
    emit(ReleaseState(range: s.range, agentId: s.agentId, onlyMissing: s.onlyMissing, loading: true, data: s.data));
    try {
      final d = await _api.releaseCheck(s.range.fromText, s.range.toText, agentId: s.agentId, onlyMissing: s.onlyMissing);
      emit(ReleaseState(range: s.range, agentId: s.agentId, onlyMissing: s.onlyMissing, data: d));
    } on ApiFailure catch (e) {
      emit(ReleaseState(range: s.range, agentId: s.agentId, onlyMissing: s.onlyMissing, data: s.data, error: e.message));
    } catch (_) {
      emit(ReleaseState(range: s.range, agentId: s.agentId, onlyMissing: s.onlyMissing, data: s.data, error: 'Could not load. Pull to try again.'));
    }
  }
}
