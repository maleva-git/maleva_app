import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/network/legacy_api_repository.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:intl/intl.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_api.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_models.dart';
import 'package:maleva/core/widgets/ui/ui.dart';

import '../../../../../core/theme/tokens.dart';
import '../../../../../core/models/model.dart';
import '../../../../../core/utils/app_globals.dart';
import '../../../../mastersearch/Port.dart';
import '../../../../mastersearch/Employee.dart';

import '../bloc/vesselplanningweb_bloc.dart';
import '../bloc/vesselplanningweb_event.dart';
import '../bloc/vesselplanningweb_state.dart';
import '../data/vesselplanningweb_repository.dart';
import '../models/clearance_rules.dart';
import '../models/vesselplanningweb_model.dart';
import 'clearance/clearance_job_sheet.dart';
import 'clearance/clearance_widgets.dart';
import 'port_search_field.dart';
import 'vesselplanning_update_sheet.dart';
import 'vesselplanningweb_saved_sheet.dart';
import 'package:maleva/core/models/shared/employee_model.dart';

const kGradient = LinearGradient(
  colors: [AppTokens.invoiceHeaderStart, colour.kHeaderGradEnd],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// The card's "Loading Vessel": the loading vessel's name with its type after it ("MSC ANNA (CONTAINER)"), as the
/// web's "Load Vessel" and "L Vessel Type" columns; only the type when no name is set.
String loadingVesselText(VesselPlanningWebModel data) {
  final name = data.loadingvesselname.trim();
  final type = data.vessel.trim();
  if (name.isEmpty) return type;
  if (type.isEmpty || type.toUpperCase() == name.toUpperCase()) return name;
  return '$name ($type)';
}

class VesselPlanningWebTab extends StatelessWidget {
  final bool pageView;
  final bool pageAdd;
  final bool pageEdit;
  final bool pageDelete;

  const VesselPlanningWebTab({
    super.key,
    this.pageView = true,
    this.pageAdd = true,
    this.pageEdit = true,
    this.pageDelete = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!pageView) {
      return Scaffold(
        appBar: AppBar(title: Text('Access Denied')),
        body: Center(
            child: Text('You do not have permission to view this page.')),
      );
    }

    return BlocProvider(
      create: (context) => VesselPlanningWebBloc(
        repository: VesselPlanningWebRepository(),
      )..add(FetchVesselPlanningSearch(
          fromDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
          toDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
          etaType: 3,
          searchPorts: '',
          deliveryDone: true,
          employeeId: 0,
        )),
      child: VesselPlanningWebView(
        pageAdd: pageAdd,
        pageEdit: pageEdit,
        pageDelete: pageDelete,
      ),
    );
  }
}

class VesselPlanningWebView extends StatefulWidget {
  final bool pageAdd;
  final bool pageEdit;
  final bool pageDelete;

  const VesselPlanningWebView({
    super.key,
    this.pageAdd = true,
    this.pageEdit = true,
    this.pageDelete = true,
  });

  @override
  _VesselPlanningWebViewState createState() => _VesselPlanningWebViewState();
}

class _VesselPlanningWebViewState extends State<VesselPlanningWebView> {
  // Data State
  List<VesselPlanningWebModel> _currentData = [];
  String _searchQuery = '';

  // View state of the phone screen (change cargo-clearance-phone-view). None of it changes what Save sends.
  /// Jobs under each vessel (true) or the flat plan order with the drag handle (false).
  bool _byVessel = true;
  bool _filterOpen = false;
  bool _searchOpen = false;
  bool _changedOnly = false;
  String? _portKey;

  /// The legs whose vessel time the port changed, by sale order id; empty until the server answers.
  Map<int, List<EtaCheck>> _changed = const {};
  final TextEditingController _searchCtrl = TextEditingController();

  // Master UI State
  final TextEditingController _planningNoCtrl = TextEditingController();
  final TextEditingController _remarksCtrl = TextEditingController();
  final TextEditingController _portStringController = TextEditingController();
  final TextEditingController _dropdownSearchController =
      TextEditingController();

  DateTime _planningDate = DateTime.now();
  DateTime _etaDate = DateTime.now();
  DateTime _toDate = DateTime.now();

  int _etaType = 3; // 1: OETA, 2: L ETA, 3: A ETA
  bool _deliveryDone = true;

  // Employee
  EmployeeModel? _selectedEmployee;

  // The ports the Search Port dropdown offers.
  List<String> _ports = const [];

  // Master ID if editing
  int _currentMasterId = 0;

  @override
  void initState() {
    super.initState();
    _planningNoCtrl.text = "NEW";
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_currentMasterId == 0) {
        _fetchMaxPlanningNo();
      }
      final ports = await loadPortNames(context);
      if (mounted) setState(() => _ports = ports);
    });
  }

  Future<void> _fetchMaxPlanningNo() async {
    try {
      final repo = VesselPlanningWebRepository();
      final maxNo = await repo.getMaxVesselPlanningNo();
      if (maxNo.isNotEmpty && mounted) {
        setState(() {
          _planningNoCtrl.text = maxNo;
        });
      }
    } catch (e) {
      print('Error fetching max planning no: $e');
    }
  }

  Future<void> _selectDate(BuildContext context, int type) async {
    DateTime initial = _planningDate;
    if (type == 2) initial = _etaDate;
    if (type == 3) initial = _toDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppTokens.invoiceHeaderStart,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: colour.kTextDark,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        if (type == 1) _planningDate = picked;
        if (type == 2) _etaDate = picked;
        if (type == 3) _toDate = picked;
      });
    }
  }

  /// A saved plan opened from the saved list: the Java edit's master (`Id`, `CNumberDisplay`,
  /// `SaleDate`, `SFDate`, `STDate` yyyy-MM-dd, `Remarks`, `Search`, `EmployeeRefId`) over the
  /// list row.
  void _populateMasterData(Map<String, dynamic> masterData) {
    DateTime? day(dynamic v) => DateTime.tryParse('${v ?? ''}'.split('T').first);
    setState(() {
      _currentMasterId = (masterData['Id'] as num?)?.toInt() ?? 0;
      _planningNoCtrl.text = '${masterData['CNumberDisplay'] ?? masterData['VESSELPLANINGNoDisplay'] ?? ''}';
      _remarksCtrl.text = '${masterData['Remarks'] ?? ''}';

      final search = '${masterData['Search'] ?? ''}';
      if (search.isNotEmpty) {
        _portStringController.text = search;
      }

      final empId = (masterData['EmployeeRefId'] as num?)?.toInt() ?? 0;
      _selectedEmployee = empId > 0 ? EmployeeModel(empId, '${masterData['EmployeeName'] ?? 'Employee $empId'}', '') : null;

      _planningDate = day(masterData['SaleDate']) ?? _planningDate;
      _etaDate = day(masterData['SFDate']) ?? _etaDate;
      _toDate = day(masterData['STDate']) ?? _toDate;

      // the filter toggles are not stored with a plan
      _etaType = 3;
      _deliveryDone = false;
    });
  }

  /// The jobs after the screen's own filters: search box, port chip, ETA changed tile.
  List<VesselPlanningWebModel> get _visible => [
        for (final job in _currentData)
          if (matchesSearch(job, _searchQuery) &&
              (_portKey == null || isAtPort(job, _portKey!)) &&
              (!_changedOnly || _changed.containsKey(job.saleOrderMasterRefId)))
            job
      ];

  /// Asks the port schedule about the searched jobs. A failed read leaves the jobs as they are, unmarked.
  Future<void> _loadChanges(List<VesselPlanningWebModel> jobs) async {
    try {
      final checks = await sl<VesselChangesApi>().forJobs([for (final job in jobs) job.saleOrderMasterRefId]);
      if (mounted) setState(() => _changed = changedByJob(checks));
    } catch (_) {
      if (mounted) setState(() => _changed = const {});
    }
  }

  void _pickQuickDay(QuickDay day) {
    final range = quickRange(day, DateTime.now());
    setState(() {
      _etaDate = range.from;
      _toDate = range.to;
    });
    _doSearch();
  }

  Future<void> _refresh() async {
    final bloc = context.read<VesselPlanningWebBloc>();
    _doSearch();
    await bloc.stream.firstWhere((state) => state is VesselPlanningWebLoaded || state is VesselPlanningWebError);
  }

  void _openJob(VesselPlanningWebModel job, ClearanceSide side) {
    showClearanceJobSheet(
      context,
      job: job,
      side: side,
      changes: _changed[job.saleOrderMasterRefId] ?? const [],
      today: DateTime.now(),
      loadingVessel: loadingVesselText(job),
      onUpdate: widget.pageEdit ? () => _showUpdateSheet(context, job) : null,
    );
  }

  void _doSearch() {
    context.read<VesselPlanningWebBloc>().add(
          FetchVesselPlanningSearch(
            fromDate: DateFormat('yyyy-MM-dd').format(_etaDate),
            toDate: DateFormat('yyyy-MM-dd').format(_toDate),
            etaType: _etaType,
            searchPorts: _portStringController.text,
            deliveryDone: _deliveryDone,
            employeeId: _selectedEmployee?.Id ?? 0,
          ),
        );
  }

  void _savePlanning(BuildContext context) {
    if (!widget.pageAdd) {
      msgshow('Permission Denied', ' You do not have permission to add plannings.', Colors.white, colour.commonColorred, null, 14, null, null, context, 2);
      return;
    }

    final checkedItems = _currentData.where((e) => e.isChecked).toList();
    if (checkedItems.isEmpty) {
      msgshow('Selection Required', ' Please select at least one job to plan.', Colors.white, colour.commonColorred, null, 14, null, null, context, 2);
      return;
    }

    // the jobs in the grid's order (SortBy); the server keeps the plan's rows in this order
    final ordered = List<VesselPlanningWebModel>.from(checkedItems)..sort((x, y) => x.sortBy.compareTo(y.sortBy));
    context.read<VesselPlanningWebBloc>().add(SaveVesselPlanningEvent(
          id: _currentMasterId,
          from: _etaDate,
          to: _toDate,
          planDate: _planningDate,
          saleOrderIds: [for (final e in ordered) e.saleOrderMasterRefId],
          remarks: _remarksCtrl.text,
          search: _portStringController.text,
          employeeId: _selectedEmployee?.Id ?? AppGlobals.EmpRefId,
        ));
  }

  void _deletePlanning() async {
    final bool ok = await ConfirmationMsgYesNo(context, 'Do You Want To Delete CARGO CLEARANCE ?');
    if (ok == true) {
      if (!mounted) return;
      context
          .read<VesselPlanningWebBloc>()
          .add(DeleteVesselPlanningEvent(id: _currentMasterId));
      setState(() {
        _currentMasterId = 0;
        _planningNoCtrl.clear();
        _remarksCtrl.clear();
        _portStringController.clear();
        _searchCtrl.clear();
        for (var element in _currentData) {
          element.isChecked = false;
        }
      });
    }
  }

  void _showSavedPlanningsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => BlocProvider.value(
        value: context.read<VesselPlanningWebBloc>(),
        child: const VesselPlanningSavedSheet(),
      ),
    );
  }

  void _showUpdateSheet(BuildContext context, VesselPlanningWebModel jobData) {
    if (!widget.pageEdit) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => VesselPlanningUpdateSheet(
        jobData: jobData,
        onUpdate: (updateData) {
          context.read<VesselPlanningWebBloc>().add(
                UpdateSpecificJobEvent(
                  updateData: updateData,
                  // show the job as saved: search again
                  onSuccess: _doSearch,
                ),
              );
        },
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _planningNoCtrl.dispose();
    _remarksCtrl.dispose();
    _portStringController.dispose();
    _dropdownSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A light theme for this screen: it is read outdoors, and the filter panel below is drawn on white.
    return Theme(
      data: AppTheme.light(),
      child: Builder(builder: _buildScreen),
    );
  }

  Widget _buildScreen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cargo Clearance'),
        actions: [
          IconButton(
            icon: Icon(_searchOpen ? Icons.search_off_rounded : Icons.search_rounded),
            tooltip: _searchOpen ? 'Close search' : 'Search the jobs',
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) {
                _searchCtrl.clear();
                _searchQuery = '';
              }
            }),
          ),
          if (_currentMasterId > 0 && widget.pageDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete Cargo Clearance',
              onPressed: _deletePlanning,
            ),
          IconButton(
            icon: const Icon(Icons.folder_copy_outlined),
            tooltip: 'View Saved Plannings',
            onPressed: () => _showSavedPlanningsSheet(context),
          ),
        ],
      ),
      body: BlocConsumer<VesselPlanningWebBloc, VesselPlanningWebState>(
        listener: (context, state) {
          if (state is VesselPlanningWebError) {
            msgshow('Error', ' ${state.message}', Colors.white, colour.commonColorred, null, 14, null, null, context, 2);
          } else if (state is VesselPlanningWebActionSuccess) {
            msgshow('Success', ' ${state.message}', Colors.white, AppTokens.statusSuccess, null, 14, null, null, context, 2);
            if (state.savedId > 0) {
              // the saved plan stays open: the next save updates it
              setState(() {
                _currentMasterId = state.savedId;
                if (state.savedNo.isNotEmpty) _planningNoCtrl.text = state.savedNo;
              });
            } else if (_currentMasterId == 0) {
              _fetchMaxPlanningNo();
            }
          }

          if (state is VesselPlanningWebLoaded) {
            if (state.masterData != null) {
              _populateMasterData(state.masterData!);
            }
            _loadChanges(state.dataList);
          }
        },
        builder: (context, state) {
          final loading = state is VesselPlanningWebLoading;
          final saving = state is VesselPlanningWebActionLoading;

          if (state is VesselPlanningWebLoaded) {
            _currentData = List.from(state.dataList)..sort((a, b) => a.sortBy.compareTo(b.sortBy));
          }

          final now = DateTime.now();
          final visible = _visible;
          final groups = groupByVessel(visible);
          final ticked = _currentData.where((job) => job.isChecked).length;
          // counted before the ETA changed tile filters, so the tile keeps its number while it is on
          final changedCount = [
            for (final job in _currentData)
              if (matchesSearch(job, _searchQuery) &&
                  (_portKey == null || isAtPort(job, _portKey!)) &&
                  _changed.containsKey(job.saleOrderMasterRefId))
                job
          ].length;

          return Column(children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        ClearanceDayChips(active: activeQuickDay(_etaDate, _toDate, now), onPick: _pickQuickDay),
                        ClearanceTiles(
                          jobs: visible.length,
                          vessels: vesselCount(groups),
                          changed: changedCount,
                          changedOnly: _changedOnly,
                          onToggleChanged: () => setState(() => _changedOnly = !_changedOnly),
                        ),
                        ClearanceChipRow(
                          filterOpen: _filterOpen,
                          onFilter: () => setState(() => _filterOpen = !_filterOpen),
                          ports: portCounts([for (final job in _currentData) if (matchesSearch(job, _searchQuery)) job]),
                          portKey: _portKey,
                          onPort: (key) => setState(() => _portKey = key),
                          byVessel: _byVessel,
                          onByVessel: (value) => setState(() => _byVessel = value),
                        ),
                        if (_searchOpen)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: TextField(
                              controller: _searchCtrl,
                              autofocus: true,
                              textInputAction: TextInputAction.search,
                              onChanged: (value) => setState(() => _searchQuery = value.trim()),
                              decoration: const InputDecoration(
                                hintText: 'Job, vessel, customer, port, person',
                                prefixIcon: Icon(Icons.search_rounded),
                                isDense: true,
                              ),
                            ),
                          ),
                        if (_filterOpen) _buildMasterPanel(context),
                      ]),
                    ),
                    if (loading)
                      // SkeletonList and the state boxes scroll inside: they need the bounded height SliverFillRemaining gives
              const SliverFillRemaining(child: SkeletonList(count: 5))
                    else if (visible.isEmpty)
                      SliverFillRemaining(
                        child: EmptyState(
                          title: _currentData.isEmpty ? 'No jobs for these days' : 'No job matches',
                          message: _currentData.isEmpty
                              ? 'Pick another day above, or open Filter to change the days and ports.'
                              : 'Clear the search, the port or the ETA changed filter to see the rest.',
                          icon: Icons.directions_boat_outlined,
                          actionLabel: _currentData.isEmpty ? null : 'Show all jobs',
                          onAction: () => setState(() {
                            _searchCtrl.clear();
                            _searchQuery = '';
                            _portKey = null;
                            _changedOnly = false;
                          }),
                        ),
                      )
                    else if (_byVessel)
                      ..._vesselSlivers(groups, now)
                    else
                      _planOrderSliver(visible),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
            ),
            ClearanceSaveBar(
              ticked: ticked,
              total: _currentData.length,
              busy: saving,
              onSave: () => _savePlanning(context),
            ),
          ]);
        },
      ),
    );
  }

  /// One block per vessel: its heading stays on top while its jobs scroll. The Now line sits before the first
  /// vessel still to come, when today is among the searched days.
  List<Widget> _vesselSlivers(List<VesselGroup> groups, DateTime now) {
    final nowAt = nowIndex(groups, now, _etaDate, _toDate);
    final todaySearched = activeNowRange(now, _etaDate, _toDate);
    final next = todaySearched ? groups.indexWhere((g) => g.time != null && !g.time!.isBefore(now)) : -1;
    return [
      for (var i = 0; i < groups.length; i++) ...[
        if (nowAt == i) SliverToBoxAdapter(child: ClearanceNowLine(now: now)),
        SliverMainAxisGroup(slivers: [
          PinnedHeaderSliver(
            child: ClearanceVesselHeader(
              group: groups[i],
              today: now,
              isNext: next == i,
              change: _vesselChange(groups[i], now),
            ),
          ),
          SliverList.builder(
            itemCount: groups[i].lines.length,
            itemBuilder: (context, index) {
              final line = groups[i].lines[index];
              return ClearanceJobRow(
                key: ValueKey('${groups[i].key}|${line.job.saleOrderMasterRefId}'),
                job: line.job,
                side: line.side,
                other: line.other,
                changed: changeFor(_changed, line.job, line.side) != null,
                onTap: () => _openJob(line.job, line.side),
                onTick: (value) => setState(() => line.job.isChecked = value),
              );
            },
          ),
        ]),
      ],
      if (nowAt == groups.length) SliverToBoxAdapter(child: ClearanceNowLine(now: now)),
    ];
  }

  /// The changed time to say on a vessel's heading: the first changed leg among its jobs.
  ChangeText? _vesselChange(VesselGroup group, DateTime today) {
    for (final line in group.lines) {
      final check = changeFor(_changed, line.job, line.side);
      final text = check == null ? null : changeText(check, today);
      if (text != null) return text;
    }
    return null;
  }

  /// The flat list in the plan's own order, with the grip that moves a job. Moving is off while a filter hides
  /// jobs, because the hidden jobs would lose their place.
  Widget _planOrderSliver(List<VesselPlanningWebModel> visible) {
    final canMove = visible.length == _currentData.length;
    return SliverReorderableList(
      itemCount: visible.length,
      // onReorderItem gives the new place already counted without the moved job
      onReorderItem: (oldIndex, newIndex) {
        if (!canMove) return;
        setState(() {
          final item = _currentData.removeAt(oldIndex);
          _currentData.insert(newIndex, item);
          for (int i = 0; i < _currentData.length; i++) {
            _currentData[i].sortBy = i + 1;
          }
        });
      },
      itemBuilder: (context, index) {
        final job = visible[index];
        final side = mainSide(job);
        return ClearanceJobRow(
          key: ValueKey(job.saleOrderMasterRefId),
          job: job,
          side: side,
          changed: _changed.containsKey(job.saleOrderMasterRefId),
          onTap: () => _openJob(job, side),
          onTick: (value) => setState(() => job.isChecked = value),
          dragHandle: canMove
              ? ReorderableDragStartListener(
                  index: index,
                  child: const SizedBox(
                    width: 44,
                    height: 48,
                    child: Icon(Icons.drag_indicator_rounded, semanticLabel: 'Move this job'),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildMasterPanel(BuildContext context) {
    return ExpansionTile(
      initiallyExpanded: true,
      title: Text("Days, ports and plan details",
          style: AppTypography.heading3(color: colour.kTextDark, fontWeight: FontWeight.w700)),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      backgroundColor: Colors.white,
      collapsedBackgroundColor: Colors.white,
      children: [
        // Top Row: Planning No, Planning Date
        Row(
          children: [
            Expanded(
              child: _TextFieldItem(
                  label: "Planing No",
                  controller: _planningNoCtrl,
                  readOnly: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DateTile(
                  label: "Planing Date",
                  date: DateFormat('dd/MM/yyyy').format(_planningDate),
                  onTap: () => _selectDate(context, 1)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Second Row: From Date, To Date
        Row(
          children: [
            Expanded(
              child: _DateTile(
                  label: "From Date",
                  date: DateFormat('dd/MM/yyyy').format(_etaDate),
                  onTap: () => _selectDate(context, 2)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DateTile(
                  label: "To Date",
                  date: DateFormat('dd/MM/yyyy').format(_toDate),
                  onTap: () => _selectDate(context, 3)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // ETA Types, Delivery Done
        Row(
          children: [
            _EtaChip(
                label: 'O ETA',
                selected: _etaType == 1,
                onTap: () => setState(() => _etaType = 1)),
            const SizedBox(width: 8),
            _EtaChip(
                label: 'L ETA',
                selected: _etaType == 2,
                onTap: () => setState(() => _etaType = 2)),
            const SizedBox(width: 8),
            _EtaChip(
                label: 'A ETA',
                selected: _etaType == 3,
                onTap: () => setState(() => _etaType = 3)),
            const Spacer(),
            Checkbox(
              value: _deliveryDone,
              onChanged: (val) => setState(() => _deliveryDone = val ?? true),
              activeColor: AppTokens.invoiceHeaderStart,
            ),
            Text("Onboard Done",
                style: AppTypography.bodyMedium()),
          ],
        ),
        const SizedBox(height: 12),
        // Ports and Employee
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Search Port",
                      style: AppTypography.heading1()),
                  const SizedBox(height: 6),
                  PortSearchField(controller: _portStringController, ports: _ports),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Add Port",
                      style: AppTypography.heading1()),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () {
                      Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const Port(Searchby: 1, SearchId: 0)))
                          .then((res) {
                        if (res != null && res is String) {
                          final currentText = _portStringController.text.trim();
                          if (currentText.isEmpty) {
                            _portStringController.text = res;
                          } else {
                            final portsList = currentText
                                .split(',')
                                .map((e) => e.trim())
                                .toList();
                            if (!portsList.contains(res)) {
                              _portStringController.text = '$currentText,$res';
                            }
                          }
                        }
                      });
                    },
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: colour.kCardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTokens.maintCardBorder),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.centerLeft,
                      child: Text('Select Port',
                          style: AppTypography.heading2(),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Employee",
                      style: AppTypography.heading1()),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      await sl<LegacyApiRepository>().SelectEmployee(context, 'Sales', '');
                      if (!mounted) return;
                      if (!context.mounted) return;
                      final res = await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  const Employee(Searchby: 1, SearchId: 0)));
                      if (res != null && res is EmployeeModel) {
                        setState(() => _selectedEmployee = res);
                      }
                    },
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: colour.kCardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTokens.maintCardBorder),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _selectedEmployee?.AccountName ?? 'Select Emp',
                        style: AppTypography.heading2(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Remarks
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Remarks",
                      style: AppTypography.heading1()),
                  const SizedBox(height: 6),
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: colour.kCardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTokens.maintCardBorder),
                    ),
                    child: TextField(
                      controller: _remarksCtrl,
                      style: AppTypography.heading2(),
                      decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Action Buttons
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: kGradient,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: AppTokens.invoiceHeaderStart.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _doSearch,
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: Text(
                          'VIEW',
                          style: AppTypography.heading2(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 48,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTokens.statusSuccess, // Replaced Colors.green with standard token
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: AppTokens.statusSuccess.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _savePlanning(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: Text(
                          'SAVE',
                          style: AppTypography.heading2(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TextFieldItem extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool readOnly;
  const _TextFieldItem(
      {required this.label, required this.controller, this.readOnly = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: AppTypography.heading1()),
        const SizedBox(height: 6),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: readOnly ? Colors.grey.shade200 : colour.kCardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTokens.maintCardBorder),
          ),
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            style: AppTypography.heading2(),
            decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 12)),
          ),
        ),
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  final String label;
  final String date;
  final VoidCallback onTap;
  const _DateTile(
      {required this.label, required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: AppTypography.heading1()),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: colour.kCardBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTokens.maintCardBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Icon(Icons.calendar_today,
                    size: 18, color: AppTokens.invoiceHeaderStart),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(date,
                        style: AppTypography.heading2(),
                        overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EtaChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _EtaChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? AppTokens.invoiceHeaderStart : Colors.transparent,
          border: Border.all(
              color: selected
                  ? AppTokens.invoiceHeaderStart
                  : AppTokens.maintCardBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: AppTypography.bodySmall(color: selected ? Colors.white : AppTokens.planTextMuted, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─── Job Card ─────────────────────────────────────────────────────────────────
