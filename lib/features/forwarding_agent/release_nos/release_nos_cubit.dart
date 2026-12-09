import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/rti/rti_api.dart';

/// Pending = FW jobs with a release no still to give; given = FW jobs with all given.
enum ReleaseNosFilter { pending, given }

class ReleaseNosState {
  const ReleaseNosState({
    required this.tab,
    required this.from,
    required this.to,
    this.cards = const [],
    this.pendingCount = 0,
    this.loading = false,
    this.error,
    this.savingKey,
    this.search = '',
    this.found,
    this.finding = false,
    this.findError,
  });

  final ReleaseNosFilter tab;
  final DateTime from;
  final DateTime to;
  final List<ReleaseNoCard> cards;

  /// Release nos still to give in the range (both tabs show it).
  final int pendingCount;
  final bool loading;
  final String? error;

  /// The row being saved ("fwJobId-jobId-leg"), so only its button spins.
  final String? savingKey;

  /// Owner 2026-11-30: the SMK no (or job no) typed in the search box; '' = no search.
  final String search;

  /// The SMK no looked up on the server when it is not in the list (other dates, or not on this agent's stops).
  final SmkRelease? found;
  final bool finding;
  final String? findError;

  /// The cards shown: all, or only the rows whose SMK no / job no holds the search (both tabs are read while searching).
  List<ReleaseNoCard> get visibleCards => filterReleaseCards(cards, search);

  ReleaseNosState copyWith({
    ReleaseNosFilter? tab,
    DateTime? from,
    DateTime? to,
    List<ReleaseNoCard>? cards,
    int? pendingCount,
    bool? loading,
    String? error,
    bool clearError = false,
    String? savingKey,
    bool clearSaving = false,
    String? search,
    SmkRelease? found,
    bool clearFound = false,
    bool? finding,
    String? findError,
    bool clearFindError = false,
  }) =>
      ReleaseNosState(
        tab: tab ?? this.tab,
        from: from ?? this.from,
        to: to ?? this.to,
        cards: cards ?? this.cards,
        pendingCount: pendingCount ?? this.pendingCount,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        savingKey: clearSaving ? null : (savingKey ?? this.savingKey),
        search: search ?? this.search,
        found: clearFound ? null : (found ?? this.found),
        finding: finding ?? this.finding,
        findError: clearFindError ? null : (findError ?? this.findError),
      );
}

/// Letters and digits only, upper case: "j25d11 006879" and "J25D11006879" match.
String releaseSearchKey(String? text) => (text ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// Owner 2026-11-30: the cards with only the rows whose SMK no or job no holds [search]; cards with no such row drop out.
List<ReleaseNoCard> filterReleaseCards(List<ReleaseNoCard> cards, String search) {
  final key = releaseSearchKey(search);
  if (key.isEmpty) return cards;
  final out = <ReleaseNoCard>[];
  for (final c in cards) {
    final rows = c.rows.where((r) => releaseSearchKey(r.smkNo).contains(key) || releaseSearchKey(r.jobNo).contains(key)).toList();
    if (rows.isNotEmpty) out.add(c.withRows(rows));
  }
  return out;
}

/// The row key used for the text box and the spinner.
String releaseRowKey(ReleaseNoCard card, ReleaseNoRow row) => '${card.fwJobId}-${row.jobId}-${row.leg}';

/// Release nos per FW job (owner 2026-11-02): the agent's FW jobs, the release nos he still has to give (or has given),
/// typed and saved on the row. A save goes through the same stop as the stop card (RTI stop or hand-typed FW job stop),
/// so it lands on the job's forwarding leg; the list is read again after it.
class ReleaseNosCubit extends Cubit<ReleaseNosState> {
  ReleaseNosCubit(this._api, {DateTime? now})
      : super(ReleaseNosState(
          tab: ReleaseNosFilter.pending,
          from: _dayOf(now ?? DateTime.now()).subtract(const Duration(days: 30)),
          to: _dayOf(now ?? DateTime.now()).add(const Duration(days: 7)),
          loading: true,
        ));

  final RtiApi _api;

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      // while searching both Pending and Given are read, so an SMK no is found whichever it is
      final page = await _api.releaseNos(state.from, state.to,
          pending: state.search.trim().isEmpty ? state.tab == ReleaseNosFilter.pending : null);
      if (!isClosed) emit(state.copyWith(cards: page.cards, pendingCount: page.pending, loading: false));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e is ApiFailure ? e.message : 'Could not load the release nos'));
    }
  }

  Future<void> showTab(ReleaseNosFilter tab) async {
    if (tab == state.tab) return;
    emit(state.copyWith(tab: tab, cards: const []));
    await load();
  }

  /// The search box changed: filters the list; the list is read again only when a search starts or ends.
  Future<void> setSearch(String text) async {
    final wasOn = state.search.trim().isNotEmpty;
    final isOn = text.trim().isNotEmpty;
    emit(state.copyWith(search: text, clearFound: true, clearFindError: true));
    if (wasOn != isOn) await load();
  }

  /// The SMK no is not in the list: asks the server for its job and release no (any date, any stop).
  Future<void> findSmk() async {
    final smk = state.search.trim();
    if (smk.isEmpty) return;
    emit(state.copyWith(finding: true, clearFound: true, clearFindError: true));
    try {
      final found = await _api.releaseBySmk(smk);
      if (!isClosed) emit(state.copyWith(finding: false, found: found));
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(finding: false, findError: e is ApiFailure ? e.message : 'Could not find SMK no $smk'));
      }
    }
  }

  /// Gives the release no of the SMK no found by [findSmk]; throws the server's message for the screen.
  Future<void> saveFound(String releaseNo) async {
    final found = state.found;
    final text = releaseNo.trim();
    if (found == null) return;
    if (text.isEmpty) throw const ApiFailure('Type the release no');
    emit(state.copyWith(savingKey: 'smk-${found.smkNo}'));
    try {
      final saved = await _api.saveReleaseBySmk(found.smkNo, text);
      if (!isClosed) emit(state.copyWith(found: saved));
      await load();
    } finally {
      if (!isClosed) emit(state.copyWith(clearSaving: true));
    }
  }

  Future<void> setRange(DateTime from, DateTime to) async {
    emit(state.copyWith(from: _dayOf(from), to: _dayOf(to)));
    await load();
  }

  /// Saves one row's release no; throws the server's message for the screen. The list is read again after.
  Future<void> save(ReleaseNoCard card, ReleaseNoRow row, String releaseNo) async {
    final text = releaseNo.trim();
    if (text.isEmpty) throw const ApiFailure('Type the release no');
    emit(state.copyWith(savingKey: releaseRowKey(card, row)));
    try {
      if (card.source == 'FW') {
        await _api.saveFwStopRelease(card.stopId, row.jobId, text, leg: row.leg);
      } else {
        await _api.saveStopRelease(card.stopId, row.jobId, text, leg: row.leg);
      }
      await load();
    } finally {
      if (!isClosed) emit(state.copyWith(clearSaving: true));
    }
  }
}
