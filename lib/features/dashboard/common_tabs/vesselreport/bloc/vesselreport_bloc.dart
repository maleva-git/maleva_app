import 'package:maleva/core/session/work_jobs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/employee/employee_api.dart';

import '../data/vessel_report_repository.dart';
import 'vesselreport_event.dart';
import 'vesselreport_state.dart';

class VesselBloc extends Bloc<VesselEvent, VesselState> {
  final VesselReportRepository repository;

  VesselBloc({required this.repository}) : super(const VesselInitial()) {
    on<LoadVesselDataEvent>(_onLoadVesselData);
    on<UpdatePortEvent>(_onUpdatePort);
    on<ClearPortEvent>(_onClearPort);
    on<AddPortToSearchEvent>(_onAddPortToSearch);
    on<ClearSearchEvent>(_onClearSearch);
    on<UpdateVesselDateEvent>(_onUpdateVesselDate);
  }

  Future<void> _onLoadVesselData(
      LoadVesselDataEvent event,
      Emitter<VesselState> emit,
      ) async {
    String currentPort = '';
    String currentSearch = '';
    bool currentIsPlanToday = event.type == 0;

    if (state is VesselLoadedState) {
      final s = state as VesselLoadedState;
      currentPort = s.portName;
      currentSearch = s.searchText;
    } else if (state is VesselFieldUpdatedState) {
      final s = state as VesselFieldUpdatedState;
      currentPort = s.portName;
      currentSearch = s.searchText;
    }

    emit(const VesselLoadingState());

    try {
      DateTime now = DateTime.now();
      DateTime newDate = now.add(Duration(days: event.type));
      String fromDate = DateFormat('yyyy-MM-dd').format(newDate);
      String toDate = DateFormat('yyyy-MM-dd').format(newDate);

      if (event.type == 0) {
        fromDate = "2025-02-01";
      }
      // Boarding work (role 500 / 600 or a boarding extra job): auto-load the employee's ports as Search
      String searchValue = currentSearch;
      if (WorkJobs.current().isBoarding && currentSearch.isEmpty) {
        // read directly so a failed lookup shows as an error with Retry, never as "no ports, no jobs"
        // (GetEmployeeport answers [] on any failure; boarding-vsl-officer-view, owner 2026-11-19)
        final List<String> employeePorts =
            await sl<EmployeeApi>().portNames(AppGlobals.storagenew.getInt('EmpRefId') ?? 0);
        if (employeePorts.isEmpty) {
          // If no ports are assigned to this user, do not load all ports. Just return empty.
          emit(VesselLoadedState(
            vesselList: const [],
            isPlanToday: currentIsPlanToday,
            portName: currentPort,
            searchText: '',
          ));
          return;
        }
        searchValue = employeePorts.join(',');
      }

      final resultData = await repository.fetchVesselPlanningData(
        comid: AppGlobals.storagenew.getInt('Comid') ?? 0,
        fromDate: fromDate,
        toDate: toDate,
        search: searchValue,
      );

      // 🔍 DEBUG: Print the API response data in console
      debugPrint('🔍 VESSELPLANINGDB Response: $resultData');

      if (resultData.isEmpty) {
        emit(VesselLoadedState(
          vesselList: const [],
          isPlanToday: currentIsPlanToday,
          portName: currentPort,
          searchText: searchValue,
        ));
        return;
      }

      {
        final List<Map<String, dynamic>> list = List<Map<String, dynamic>>.of(resultData);

        list.sort((a, b) {
          String nameA = a['port']?.toString().toLowerCase() ?? '';
          String nameB = b['port']?.toString().toLowerCase() ?? '';
          return nameA.compareTo(nameB);
        });

        emit(VesselLoadedState(
          vesselList: list,
          isPlanToday: currentIsPlanToday,
          portName: currentPort,
          searchText: searchValue,
        ));
      }
    } catch (error) {
      // The repository throws clear errors; we emit them directly to the UI
      emit(VesselErrorState(errorMessage: error.toString()));
    }
  }

  void _onUpdatePort(UpdatePortEvent event, Emitter<VesselState> emit) {
    String currentSearch = _getCurrentSearch();
    emit(VesselFieldUpdatedState(portName: event.portName, searchText: currentSearch));
  }

  void _onClearPort(ClearPortEvent event, Emitter<VesselState> emit) {
    String currentSearch = _getCurrentSearch();
    emit(VesselFieldUpdatedState(portName: '', searchText: currentSearch));
  }

  Future<void> _onAddPortToSearch(AddPortToSearchEvent event, Emitter<VesselState> emit) async {
    String newSearch = event.currentSearch.isEmpty
        ? event.portName
        : '${event.currentSearch},${event.portName}';
    emit(VesselFieldUpdatedState(portName: '', searchText: newSearch));
  }

  void _onClearSearch(ClearSearchEvent event, Emitter<VesselState> emit) {
    String currentPort = _getCurrentPort();
    emit(VesselFieldUpdatedState(portName: currentPort, searchText: ''));
  }

  String _getCurrentSearch() {
    if (state is VesselLoadedState) return (state as VesselLoadedState).searchText;
    if (state is VesselFieldUpdatedState) return (state as VesselFieldUpdatedState).searchText;
    return '';
  }

  String _getCurrentPort() {
    if (state is VesselLoadedState) return (state as VesselLoadedState).portName;
    if (state is VesselFieldUpdatedState) return (state as VesselFieldUpdatedState).portName;
    return '';
  }

  Future<void> _onUpdateVesselDate(UpdateVesselDateEvent event, Emitter<VesselState> emit) async {
    final currentState = state;
    emit(const VesselUpdateActionLoading());
    try {
      final message = await repository.updateVesselPlanningDates(event.updateData);
      // Wait for 1 second before showing success to ensure UI has time to load
      await Future.delayed(const Duration(milliseconds: 500));
      emit(VesselUpdateActionSuccess(message: message));
      event.onSuccess();
      if (currentState is VesselLoadedState) {
        emit(currentState); // Restore the loaded state so list remains visible
      }
    } catch (e) {
      emit(VesselUpdateActionError(message: e.toString()));
      if (currentState is VesselLoadedState) {
        emit(currentState);
      }
    }
  }
}