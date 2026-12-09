import 'package:maleva/core/planning/planning_api.dart' show PlanSaveConflict;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/features/planning/data/js_values.dart';
import 'package:maleva/features/planning/data/planning_board_stops.dart';
import 'package:maleva/features/planning/bloc/plan_cubit_base.dart';
import 'package:maleva/features/planning/bloc/plan_row_ops.dart';
import 'package:maleva/features/planning/bloc/plan_rti_ops.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/planning_repository.dart';
import 'package:maleva/features/planning/data/planning_rules.dart';
import 'package:maleva/features/planning/data/planning_save_payload.dart';
import 'package:maleva/features/planning/models/fleet_options.dart';
import 'package:maleva/features/planning/models/plan_header.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:maleva/features/rti/data/rti_from_planning.dart';

/// The plan screen (the web's `usePlanningListPage`): access, the plan's form and rows, search,
/// load, save, delete and the row and RTI actions (in [PlanRowOps] and [PlanRtiOps]).
class PlanCubit extends Cubit<PlanState> with PlanCubitBase, PlanRowOps, PlanRtiOps {
  PlanCubit({required this.repo, required this.rtiFromPlanning, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(PlanState(header: PlanHeader.fresh((clock ?? DateTime.now)())));

  @override
  final PlanningRepository repo;
  @override
  final RtiFromPlanning rtiFromPlanning;
  final DateTime Function() _clock;

  /// Only the newest plan load may touch the screen (`planLoadSeqRef`).
  int _loadSeq = 0;

  /// The FROM day the start places were last asked for (yesterday's plan DEST on ORIGIN).
  String _startPlacesDay = '';

  @override
  void onChange(Change<PlanState> change) {
    super.onChange(change);
    final from =
        PlanningBoardStops.isoDay(change.nextState.header.pickupFromDate) ?? '';
    if (from != _startPlacesDay) {
      _startPlacesDay = from;
      _loadStartPlaces(from);
    }
  }

  /// Where each truck starts: the board's WORKING place on the day before FROM. Show only,
  /// and quiet on failure - ORIGIN then shows the job's own origin.
  Future<void> _loadStartPlaces(String from) async {
    Map<int, PlanStartPlace> places = const {};
    if (from.isNotEmpty) {
      try {
        places = await repo.startPlaces(from);
      } catch (_) {
        places = const {};
      }
    }
    if (isClosed || from != _startPlacesDay) return;
    if (places.isEmpty && state.startPlaces.isEmpty) return;
    emit(state.copyWith(startPlaces: places));
  }

  DateTime get today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  /// Opens the screen: the role's actions (VIEW only on failure), the pickers, then the plan
  /// [planId] or a new plan's number.
  Future<void> start({int? planId}) async {
    emit(state.copyWith(phase: PlanPhase.loading));
    Set<String> actions;
    try {
      actions = await repo.access();
    } catch (_) {
      actions = const {'VIEW'};
    }
    final lookups = await Future.wait<Object>([repo.ports(), repo.trucks(), repo.drivers()]);
    if (isClosed) return;
    emit(state.copyWith(
      actions: actions,
      ports: lookups[0] as List<String>,
      trucks: lookups[1] as List<TruckOption>,
      drivers: lookups[2] as List<DriverOption>,
    ));
    await _loadRegularDrivers();
    try {
      final employees = await repo.employees();
      if (isClosed) return;
      emit(state.copyWith(employees: employees, phase: PlanPhase.ready));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(phase: PlanPhase.employeesFailed));
      if ((planId ?? 0) <= 0) notify('Failed to load employees. Please refresh.', NoticeKind.error);
      return;
    }
    if ((planId ?? 0) > 0) {
      await loadPlan(id: planId);
    } else {
      await _loadNextNumber();
    }
  }

  Future<void> _loadNextNumber() async {
    try {
      final no = await repo.nextNumber();
      if (!isClosed) emit(state.copyWith(header: state.header.copyWith(planningNo: no)));
    } catch (_) {
      // a preview only; the number is taken on save
    }
  }

  /// A form change. [counts] marks it unsaved (plan date, remarks, employee); the search
  /// fields do not.
  void updateHeader(PlanHeader Function(PlanHeader) change, {bool counts = false}) =>
      emit(state.copyWith(header: change(state.header), headerChanged: counts ? true : null, searchError: () => null));

  /// PORT "Add": the port joins the search text.
  void appendPort() {
    final next = PlanningRules.appendPort(state.header);
    if (next != null) updateHeader((h) => h.copyWith(searchText: next));
  }

  /// Today / Tomorrow / This week (to Sunday) for FROM and TO.
  void setQuickRange(String which) {
    final t = today;
    final (from, to) = switch (which) {
      'tomorrow' => (t.add(const Duration(days: 1)), t.add(const Duration(days: 1))),
      'week' => (t, t.add(Duration(days: DateTime.sunday - t.weekday))),
      _ => (t, t),
    };
    updateHeader((h) => h.copyWith(pickupFromDate: PlanHeader.ymd(from), pickupToDate: PlanHeader.ymd(to)));
  }

  /// The phone's day bar ‹ ›: FROM and TO move together by [days], then the jobs are searched
  /// again. A new plan only - a saved plan keeps its own dates (the bar hides the arrows).
  Future<void> shiftDays(int days) async {
    if (state.editId > 0) return;
    String move(String value) {
      final day = PlanningBoardStops.isoDay(value);
      if (day == null) return value;
      final p = day.split('-').map(int.parse).toList();
      return PlanHeader.ymd(DateTime(p[0], p[1], p[2] + days));
    }
    final from = state.header.pickupFromDate.isEmpty ? PlanHeader.ymd(today) : state.header.pickupFromDate;
    final to = state.header.pickupToDate.isEmpty ? from : state.header.pickupToDate;
    updateHeader((h) => h.copyWith(pickupFromDate: move(from), pickupToDate: move(to)));
    await search();
  }

  /// Search (`handleSearch`): the refusals, then `POST /api/planing/search`. A new plan takes the
  /// jobs found; a saved plan merges them. A failure clears the grid, as on the web.
  Future<void> search() async {
    if (state.searching) return;
    final refusal = PlanningRules.searchRefusal(state.header);
    if (refusal != null) {
      emit(state.copyWith(searchError: () => refusal));
      notify(refusal, NoticeKind.error);
      return;
    }
    emit(state.copyWith(searching: true, searchError: () => null));
    try {
      final found = await repo.search(PlanningRules.searchPayload(repo.companyId, state.header));
      if (isClosed) return;
      final saved = state.editId > 0;
      final merge = PlanningRules.mergeSearch(savedPlan: saved, current: state.rows, found: found);
      emit(state.copyWith(rows: merge.rows, searching: false, structureChanged: merge.rows.isNotEmpty ? true : null));
      notify(saved ? 'Planning data loaded successfully (${merge.added} added · ${merge.refreshed} refreshed)' : 'Planning data loaded successfully');
      await syncRtiStatuses();
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(rows: const [], searching: false));
      notify(errorText(e, 'Search failed'), NoticeKind.error);
    }
  }

  /// PLAN NO: digits only; an empty or unusable value does nothing.
  Future<void> openPlanNumber(String typed) async {
    final no = PlanningRules.parsePlanningNo(typed);
    if (no == null) return;
    await loadPlan(planningNo: no);
  }

  /// Loads a saved plan (`loadPlanningForEdit`). Reading the plan already open keeps the rows
  /// with unsaved edits; another plan replaces everything.
  Future<void> loadPlan({int? id, int? planningNo}) async {
    final seq = ++_loadSeq;
    emit(state.copyWith(fetchingPlan: true));
    try {
      final loaded = await repo.load(id: id, planningNo: planningNo);
      if (seq != _loadSeq || isClosed) return;
      if (loaded == null) throw StateError('Planning data not found');
      final samePlan = loaded.editId > 0 && loaded.editId == state.editId;
      final h = loaded.header;
      final header = state.header.copyWith(
        planningNo: h['planningNo'],
        planningDate: h['planningDate'],
        pickupFromDate: h['pickupFromDate'],
        pickupToDate: h['pickupToDate'],
        port: h['port'],
        employee: h['employee'],
        remarks: h['remarks'],
        searchText: h['searchText'],
        saveVersion: loaded.saveVersion,
      );
      List<PlanLine> rows = loaded.lines;
      if (samePlan && state.dirtyJobIds.isNotEmpty && state.rows.isNotEmpty) {
        rows = [
          for (final incoming in loaded.lines)
            state.dirtyJobIds.contains(incoming.saleOrderMasterRefId)
                ? state.rows.where((r) => r.saleOrderMasterRefId == incoming.saleOrderMasterRefId).firstOrNull ?? incoming
                : incoming,
        ];
      }
      final keptUids = {for (final r in rows) r.uid};
      emit(state.copyWith(
        editId: loaded.editId,
        header: header,
        rows: rows,
        fetchingPlan: false,
        dirtyJobIds: samePlan ? null : const {},
        changedUids: samePlan ? state.changedUids.intersection(keptUids) : const {},
        structureChanged: samePlan ? null : false,
        headerChanged: false,
        selectedUid: samePlan ? null : () => null,
        rtiKey: '',
      ));
      await syncRtiStatuses();
    } catch (e) {
      if (seq != _loadSeq || isClosed) return;
      emit(state.copyWith(fetchingPlan: false));
      notify(errorText(e, 'Failed to load planning'), NoticeKind.error);
    }
  }

  /// Save (`savePlanning` + `handleSave`): the checks, one request, one success message, then the
  /// plan is read again in place (Q-TOAST: the message is shown once).
  Future<bool> save({bool overwrite = false}) async {
    if (state.saving) return false;
    if (!guardWrite()) return false;
    final request = PlanningSavePayload.build(
      companyId: repo.companyId,
      editId: state.editId,
      header: state.header,
      rows: state.rows,
      userId: repo.userId,
      employeeId: repo.employeeId,
      overwrite: overwrite,
    );
    final refusal = PlanningSavePayload.refusal(request);
    if (refusal != null) {
      notify(refusal, NoticeKind.error);
      return false;
    }
    // Read before saving: the save reloads or resets the rows.
    final boardStops = PlanningBoardStops.collect(state.header, state.rows);
    final truckNames = {
      for (final r in state.rows)
        if (r.truckRefid > 0)
          r.truckRefid: r.truckNameD.isNotEmpty ? r.truckNameD : r.truckName
    };
    emit(state.copyWith(saving: true));
    try {
      final result = await repo.save(request);
      if (isClosed) return true;
      final existing = state.editId > 0;
      final serverMessage = (result['message'] ?? '').toString().trim();
      final saved = serverMessage.isNotEmpty ? serverMessage : (existing ? 'Planning updated successfully' : 'Planning saved successfully');
      final newId = int.tryParse('${result['id'] ?? result['Id'] ?? ''}') ?? 0;
      final id = existing ? state.editId : newId;
      emit(state.copyWith(saving: false, dirtyJobIds: const {}, changedUids: const {}, structureChanged: false, headerChanged: false));
      final boardNote =
          await _saveBoardStops(boardStops, truckNames, planningId: id);
      if (isClosed) return true;
      if (boardNote != null) notify(boardNote.isEmpty ? saved : '$saved · $boardNote');
      if (id > 0) {
        await loadPlan(id: id);
      } else {
        _reset();
        await _loadNextNumber();
      }
      return true;
    } on PlanSaveConflict catch (c) {
      // Saved by someone else since this plan was opened: nothing was written. The page asks
      // "Reload or save over it?" (change plan-save-keeps-changes).
      if (isClosed) return false;
      emit(state.copyWith(saving: false, conflict: PlanConflictNotice(c, ++_conflictSeq)));
      return false;
    } catch (e) {
      if (isClosed) return false;
      emit(state.copyWith(saving: false));
      notify(errorText(e, 'Error saving planning'), NoticeKind.error);
      return false;
    }
  }

  int _conflictSeq = 0;

  /// The job DESTs onto the Truck Location Board, after the plan itself saved (the web's
  /// `saveBoardStops`). With the saved plan's id it goes even with no DEST left, so the
  /// server clears the places this plan wrote before. A board failure never undoes the saved
  /// plan: it says so and returns null (the error is the message); otherwise the note to add
  /// to the save message.
  Future<String?> _saveBoardStops(
      List<Map<String, dynamic>> stops, Map<int, String> truckNames,
      {required int planningId}) async {
    if (stops.isEmpty && planningId <= 0) return '';
    String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
    try {
      final result = await repo.saveBoardStops(stops, planningId: planningId);
      final parts = <String>[
        if (result.cellsWritten > 0)
          '${plural(result.cellsWritten, 'truck location')} updated',
        if (result.cellsCleared > 0)
          '${plural(result.cellsCleared, 'old truck location')} cleared',
        if (result.handKept > 0)
          '${plural(result.handKept, 'place')} typed on the board kept',
      ];
      if (result.skippedTruckRefIds.isNotEmpty) {
        final names = result.skippedTruckRefIds
            .map((id) => truckNames[id] ?? 'Truck $id')
            .join(', ');
        parts.add('not on the Truck Location Board: $names');
      }
      return parts.join('; ');
    } catch (e) {
      if (!isClosed) {
        notify(
            'The plan is saved, but the truck locations were not: ${errorText(e, 'server error')}. Press Save again.',
            NoticeKind.error);
      }
      return null;
    }
  }

  /// The planner's answer to a conflict: save over it, or read the plan again (their changes come in;
  /// rows changed here are kept, as on any reload of the same plan).
  Future<bool> resolveConflict({required bool overwrite}) async {
    if (overwrite) return save(overwrite: true);
    final who = state.conflict?.conflict.who ?? 'another user';
    if (state.editId > 0) await loadPlan(id: state.editId);
    if (!isClosed) notify("$who's changes are loaded. Rows you changed are kept - check and save again.", NoticeKind.info);
    return false;
  }

  /// Delete before its confirm: false after the web's refusal.
  bool canDelete() {
    final a = state.access;
    if (!a.canDelete) {
      notify(a.deleteDeniedReason, NoticeKind.error);
      return false;
    }
    if (state.editId <= 0) {
      notify('No planning selected to delete', NoticeKind.error);
      return false;
    }
    return true;
  }

  /// Delete, after "Delete Planning": the screen then holds a new plan.
  Future<void> delete() async {
    if (state.deleting || !canDelete()) return;
    emit(state.copyWith(deleting: true));
    try {
      await repo.delete(state.editId);
      if (isClosed) return;
      _reset();
      emit(state.copyWith(deleting: false));
      notify('Planning deleted successfully');
      await _loadNextNumber();
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(deleting: false));
      notify(errorText(e, 'Error deleting planning'), NoticeKind.error);
    }
  }

  /// Clear / New plan (`handleClear`).
  Future<void> newPlan() async {
    _loadSeq++;
    _reset();
    notify('Form cleared');
    await _loadNextNumber();
  }

  /// Fleet F4: the trucks' regular drivers for the driver picker; any failure leaves the plain list.
  Future<void> _loadRegularDrivers() async {
    try {
      final list = await repo.regularDrivers();
      if (isClosed) return;
      emit(state.copyWith(regularDrivers: {for (final r in list) r.truckRefId: r}));
    } catch (_) {
      // a suggestion only
    }
  }

  /// Refresh (the web reloads the page): the pickers and the plan again; edited rows are kept.
  Future<void> refresh() async {
    final lookups = await Future.wait<Object>([repo.ports(), repo.trucks(), repo.drivers()]);
    if (isClosed) return;
    emit(state.copyWith(
        ports: lookups[0] as List<String>, trucks: lookups[1] as List<TruckOption>, drivers: lookups[2] as List<DriverOption>, rtiKey: ''));
    await _loadRegularDrivers();
    if (state.editId > 0) {
      await loadPlan(id: state.editId);
    } else {
      await syncRtiStatuses();
    }
  }

  void _reset() => emit(state.copyWith(
        editId: 0,
        header: PlanHeader.fresh(today),
        rows: const [],
        dirtyJobIds: const {},
        changedUids: const {},
        structureChanged: false,
        headerChanged: false,
        selectedUid: () => null,
        searchError: () => null,
        rtiKey: '',
        fetchingPlan: false,
      ));
}
