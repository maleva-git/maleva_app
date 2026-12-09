import 'package:maleva/core/models/shared/employee_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:maleva/core/utils/app_preferences.dart';

import '../data/fwbreakseal_repository.dart';
import 'fwbreakseal_event.dart';
import 'fwbreakseal_state.dart';

class FWBreakSealBloc extends Bloc<FWBreakSealEvent, FWBreakSealState> {
  final FWBreakSealRepository repository;

  // Local caches to replace objfun globals
  List<Map<String, dynamic>> _allJobs = [];
  List<EmployeeModel> _employees = [];
  Map<String, dynamic> _currentEditData = {};
  /// fw7: the release no each slot (1-3) had when its SMK no was picked, to save only a changed one.
  final Map<int, String> _releaseAtPick = {};

  FWBreakSealBloc({required this.repository})
      : super(FWBreakSealState(
    userName: AppPreferences.getUsername(),
  )) {
    on<FWBreakSealInitialised>(_onInitialised);
    on<FWBreakSealTabChanged>(_onTabChanged);
    on<FWBreakSealSmkChanged>(_onSmkChanged);
    on<FWBreakSealSmkSelected>(_onSmkSelected);
    on<FWBreakSealOverlayClosed>(_onOverlayClosed);
    on<FWBreakSealEmpSearchTapped>(_onEmpSearchTapped);
    on<FWBreakSealEmpSelected>(_onEmpSelected);
    on<FWBreakSealExRefChanged>(_onExRefChanged);
    on<FWBreakSealUpdateSubmitted>(_onUpdateSubmitted);
    on<FWBreakSealCleared>(_onCleared);
  }

  Future<void> _onInitialised(FWBreakSealInitialised event, Emitter<FWBreakSealState> emit) async {
    emit(state.copyWith(isLoading: true));
    try {
      // Fetch data that was previously global
      _allJobs = await repository.fetchJobs(3);
      _employees = await repository.fetchEmployees();
    } catch (e, stack) { debugPrint("Error caught globally: $e\n$stack"); }
    emit(state.copyWith(isLoading: false));
  }

  void _onTabChanged(FWBreakSealTabChanged event, Emitter<FWBreakSealState> emit) {
    emit(state.copyWith(activeTab: event.index, overlayStatus: OverlayStatus.hidden));
  }

  void _onSmkChanged(FWBreakSealSmkChanged event, Emitter<FWBreakSealState> emit) {
    final value = event.value.trim();
    // fw7: the release no belongs to the SMK no — a changed SMK no starts without one until it is picked again
    _releaseAtPick[event.smkType] = '';
    emit(_applySlot(state, event.smkType, state.slotFor(event.smkType).copyWith(smkNo: value, exRef: '')));

    if (value.isEmpty) {
      emit(state.copyWith(overlayStatus: OverlayStatus.hidden, suggestions: const []));
      return;
    }

    final String field = event.smkType == 1
        ? 'forwardingSMKNo'
        : event.smkType == 2 ? 'forwardingSMKNo2' : 'forwardingSMKNo3';

    final filtered = _allJobs.where((e) => '${e[field] ?? ''}'.contains(value)).toList();

    emit(state.copyWith(
      suggestions: filtered,
      overlayStatus: filtered.isEmpty ? OverlayStatus.hidden : OverlayStatus.visible,
      overlayForType: event.smkType,
    ));

    if (filtered.isEmpty) {
      // Emitting error instead of triggering UI toast directly
      emit(state.copyWith(
        screenStatus: FWScreenStatus.failure,
        errorMessage: "Enter Correct Smk No",
      ));
      // Reset status so it can be fired again if needed
      emit(state.copyWith(screenStatus: FWScreenStatus.idle));
    }
  }

  Future<void> _onSmkSelected(FWBreakSealSmkSelected event, Emitter<FWBreakSealState> emit) async {
    emit(state.copyWith(isLoading: true, overlayStatus: OverlayStatus.hidden));

    try {
      final int id = event.prediction['id'] as int;
      final int cNumber = event.prediction['cNumber'] as int? ?? 0;

      // Fetch specific sales order data
      _currentEditData = await repository.fetchSalesOrderDetails(id, cNumber);

      final int t = event.smkType;
      final String smkField = t == 1 ? 'forwardingSMKNo' : t == 2 ? 'forwardingSMKNo2' : 'forwardingSMKNo3';
      final String sealRefField = t == 1 ? 'sealbreakbyRefid' : t == 2 ? 'sealbreakbyRefid2' : 'sealbreakbyRefid3';

      final String smkNo = '${event.prediction[smkField] ?? ''}'.trim();
      // fw7 (owner 2026-11-18): the release no belongs to the SMK no, so it is read for this SMK no — not from the job
      final String exRef = smkNo.isEmpty ? '' : (await repository.releaseOf(smkNo) ?? '');
      _releaseAtPick[t] = exRef;
      final int sealRefId = _currentEditData[sealRefField] ?? 0;

      String empName = '';
      int empId = 0;

      if (sealRefId != 0) {
        empId = sealRefId;
        final matches = _employees.where((item) => item.Id == empId).toList();
        if (matches.isNotEmpty) empName = matches[0].AccountName;
      }

      final updatedSlot = SmkSlotData(
        smkNo: smkNo,
        exRef: exRef,
        breakByEmpId: empId,
        breakByEmpName: empName,
      );

      FWBreakSealState next = _applySlot(state, t, updatedSlot);
      emit(next.copyWith(saleOrderId: id, isLoading: false));
    } catch (e) {
      emit(state.copyWith(isLoading: false, screenStatus: FWScreenStatus.failure, errorMessage: e.toString()));
    }
  }

  void _onOverlayClosed(FWBreakSealOverlayClosed event, Emitter<FWBreakSealState> emit) {
    emit(state.copyWith(overlayStatus: OverlayStatus.hidden, suggestions: const []));
  }

  Future<void> _onEmpSearchTapped(FWBreakSealEmpSearchTapped event, Emitter<FWBreakSealState> emit) async {
    if (event.isClear) {
      final clearedSlot = state.slotFor(event.smkType).copyWith(breakByEmpId: 0, breakByEmpName: '');
      emit(_applySlot(state, event.smkType, clearedSlot));
    } else {
      // Employees are already fetched in _onInitialised.
      // The UI should handle pushing the selection screen using the state/bloc.
    }
  }

  void _onEmpSelected(FWBreakSealEmpSelected event, Emitter<FWBreakSealState> emit) {
    final updated = state.slotFor(event.smkType).copyWith(breakByEmpId: event.empId, breakByEmpName: event.empName);
    emit(_applySlot(state, event.smkType, updated));
  }

  void _onExRefChanged(FWBreakSealExRefChanged event, Emitter<FWBreakSealState> emit) {
    final updated = state.slotFor(event.smkType).copyWith(exRef: event.value);
    emit(_applySlot(state, event.smkType, updated));
  }

  Future<void> _onUpdateSubmitted(FWBreakSealUpdateSubmitted event, Emitter<FWBreakSealState> emit) async {
    final s1 = state.slot1;
    final s2 = state.slot2;
    final s3 = state.slot3;

    if (s1.isEmpty && s2.isEmpty && s3.isEmpty) {
      emit(state.copyWith(screenStatus: FWScreenStatus.failure, errorMessage: 'Enter Entry SMK No'));
      emit(state.copyWith(screenStatus: FWScreenStatus.idle));
      return;
    }

    final exCount = [s1.exRef, s2.exRef, s3.exRef].where((e) => e.isNotEmpty).length;
    if (exCount > 1) {
      emit(state.copyWith(screenStatus: FWScreenStatus.failure, errorMessage: 'Enter Proper Exit Ref Details'));
      emit(state.copyWith(screenStatus: FWScreenStatus.idle));
      return;
    }

    final smkCount = [s1.smkNo, s2.smkNo, s3.smkNo].where((e) => e.isNotEmpty).length;
    if (smkCount > 1) {
      emit(state.copyWith(screenStatus: FWScreenStatus.failure, errorMessage: 'Enter Proper Entry Details'));
      emit(state.copyWith(screenStatus: FWScreenStatus.idle));
      return;
    }

    // fw7: a release no is given for an SMK no, and cannot be taken away here (the office corrects it on the job)
    final changed = <(String, String)>[];
    for (final (int t, SmkSlotData slot) in [(1, s1), (2, s2), (3, s3)]) {
      final String before = (_releaseAtPick[t] ?? '').trim();
      final String now = slot.exRef.trim();
      if (now == before) continue;
      if (now.isNotEmpty && slot.smkNo.trim().isEmpty) {
        emit(state.copyWith(screenStatus: FWScreenStatus.failure, errorMessage: 'Pick the SMK no first: the release no belongs to the SMK no'));
        emit(state.copyWith(screenStatus: FWScreenStatus.idle));
        return;
      }
      if (now.isEmpty) {
        emit(state.copyWith(screenStatus: FWScreenStatus.failure,
            errorMessage: 'A release no cannot be removed here. Ask the office to correct it on the job.'));
        emit(state.copyWith(screenStatus: FWScreenStatus.idle));
        return;
      }
      changed.add((slot.smkNo.trim(), now));
    }

    emit(state.copyWith(isLoading: true, screenStatus: FWScreenStatus.idle));

    try {
      // the break-seal officers only (a 0 officer is left as it is); the release no is never written on the job here
      await repository.updateForwarding(state.saleOrderId, {
        'sealbreakbyRefid': s1.breakByEmpId,
        'sealbreakbyRefid2': s2.breakByEmpId,
        'sealbreakbyRefid3': s3.breakByEmpId,
      });
      for (final (smkNo, releaseNo) in changed) {
        await repository.saveRelease(smkNo, releaseNo);
      }
      for (final (int t, SmkSlotData slot) in [(1, s1), (2, s2), (3, s3)]) {
        _releaseAtPick[t] = slot.exRef.trim();
      }
      emit(state.copyWith(isLoading: false, screenStatus: FWScreenStatus.success, successMessage: 'Updated Successfully'));
    } catch (e, st) {
      emit(state.copyWith(isLoading: false, screenStatus: FWScreenStatus.failure, errorMessage: e.toString()));
      debugPrint(st.toString());
    }
  }

  void _onCleared(FWBreakSealCleared event, Emitter<FWBreakSealState> emit) {
    _releaseAtPick.clear();
    emit(state.cleared);
  }

  FWBreakSealState _applySlot(FWBreakSealState s, int type, SmkSlotData slot) {
    switch (type) {
      case 2: return s.copyWith(slot2: slot);
      case 3: return s.copyWith(slot3: slot);
      default: return s.copyWith(slot1: slot);
    }
  }
}