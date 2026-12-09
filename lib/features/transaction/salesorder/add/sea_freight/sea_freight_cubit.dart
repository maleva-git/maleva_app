import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/sea_freight/sea_freight_api.dart';
import 'package:maleva/core/sea_freight/sea_freight_models.dart';

class SeaFreightState {
  const SeaFreightState({this.jobTypes = const SeaJobTypes(), this.jobTypeId = 0, this.draft = const SeaFreightDraft(), this.touched = false});

  final SeaJobTypes jobTypes;
  final int jobTypeId;
  final SeaFreightDraft draft;

  /// Typed on this screen: a late saved answer does not replace it.
  final bool touched;

  /// IMPORT / EXPORT for a sea freight job type; null = the card is hidden and nothing is sent.
  String? get mode => jobTypes.modeOf(jobTypeId);

  SeaFreightState copyWith({SeaJobTypes? jobTypes, int? jobTypeId, SeaFreightDraft? draft, bool? touched}) => SeaFreightState(
        jobTypes: jobTypes ?? this.jobTypes,
        jobTypeId: jobTypeId ?? this.jobTypeId,
        draft: draft ?? this.draft,
        touched: touched ?? this.touched,
      );
}

/// The sale order's sea freight card. Its values stay when the job type changes (the card only hides) and go
/// with the normal Save as `seaFreight`.
class SeaFreightCubit extends Cubit<SeaFreightState> {
  SeaFreightCubit(this._api) : super(const SeaFreightState());

  final SeaFreightApi? _api;

  /// A failed call keeps the card hidden: the job saves as before.
  Future<void> loadJobTypes() async {
    if (_api == null) return;
    try {
      final types = await _api.jobTypes();
      if (!isClosed) emit(state.copyWith(jobTypes: types));
    } catch (_) {}
  }

  void setJobType(int jobTypeId) {
    if (jobTypeId != state.jobTypeId) emit(state.copyWith(jobTypeId: jobTypeId));
  }

  /// The job's saved values (`seaFreight` of the edit answer).
  void setSaved(Map<String, dynamic> saved) {
    if (state.touched || saved.isEmpty) return;
    emit(state.copyWith(draft: SeaFreightDraft.fromJava(saved)));
  }

  void setFreightLoad(String value) => _change(state.draft.copyWith(freightLoad: value));

  void setCbm(String value) => _change(state.draft.copyWith(cbm: value));

  void putContainer(int? index, SeaContainer container) {
    final list = [...state.draft.containers];
    if (index == null || index < 0 || index >= list.length) {
      list.add(container);
    } else {
      list[index] = container;
    }
    _change(state.draft.copyWith(containers: list));
  }

  void removeContainer(int index) {
    final list = [...state.draft.containers]..removeAt(index);
    _change(state.draft.copyWith(containers: list));
  }

  List<String> problems({required bool isNewJob, required String blNo}) =>
      state.mode == null ? [] : state.draft.problems(isNewJob: isNewJob, blNo: blNo);

  /// `seaFreight` for the save; null when the job type is not sea freight (nothing is sent).
  Map<String, dynamic>? request() => state.mode == null ? null : state.draft.toJava();

  void _change(SeaFreightDraft draft) => emit(state.copyWith(draft: draft, touched: true));
}
