import 'package:maleva/features/warehouse_stock/job_warehouse_strip.dart';
import 'package:maleva/features/transaction/salesorder/add/view/tr_quote_note.dart';
import 'package:maleva/features/job_handling/job_handling_models.dart' show isCancelStatusLabel;
import 'package:maleva/features/job_handling/job_handling_sheets.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/transaction/salesorder/add/data/salesorderadd_repository.dart';
import 'package:maleva/menu/menulist.dart';
import '../../../../mastersearch/AddressList.dart';
import '../../../../mastersearch/Agent.dart';
import '../../../../mastersearch/AgentCompany.dart';
import '../../../../mastersearch/CargoStatus.dart';
import '../../../../mastersearch/CommodityType.dart';
import '../../../../mastersearch/Employee.dart';
import '../../../../mastersearch/Location.dart';
import '../../../../mastersearch/Port.dart';
import '../../../../mastersearch/VesselType.dart';
import '../../view/view/salesorderview_tab.dart';
import '../bloc/salesorderadd_bloc.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_event.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_date_checks.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_review.dart';
import 'package:maleva/features/transaction/salesorder/add/view/sale_order_review_page.dart';
import 'package:maleva/features/transaction/salesorder/add/view/sale_order_tab_bar.dart';
import 'package:maleva/features/transaction/salesorder/add/view/pick_sheet.dart';
import 'package:maleva/features/transaction/salesorder/add/view/item_sheet.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/status_steps.dart';
import 'package:maleva/core/network/legacy_api_repository.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_time_must.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'dart:async';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/features/forwarding_requests/view/request_forwarding_sheet.dart';
import 'package:maleva/features/transaction/salesorder/add/view/end_customer_sheet.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/models/shared/customer_model.dart';
import 'package:maleva/core/models/shared/employee_model.dart';
import 'package:maleva/core/models/shared/address_details_model.dart';
import 'package:maleva/core/models/shared/location_model.dart';
import 'package:maleva/core/models/shared/agent_model.dart';
import 'package:maleva/core/models/shared/agent_company_model.dart';
import 'package:maleva/features/operations/models/job_all_status_model.dart';
import 'package:maleva/core/models/shared/product_model.dart';
import 'package:maleva/core/vessel_master/vessel_master_api.dart';
import 'package:maleva/core/vessel_master/vessel_master_models.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_pick.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_suggest_cubit.dart';
import 'package:maleva/features/transaction/salesorder/add/view/vessel_name_field.dart';
import 'package:maleva/features/operations/models/job_type_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/boat_or_berth.dart';
import 'package:maleva/features/zb_paper/zb_paper_sheet.dart';
import 'package:maleva/core/sea_freight/sea_freight_api.dart';
import 'package:maleva/features/transaction/salesorder/add/sea_freight/sea_freight_card.dart';
import 'package:maleva/features/transaction/salesorder/add/sea_freight/sea_freight_cubit.dart';

class BoldFirstLineTextController extends TextEditingController {
  BoldFirstLineTextController({super.text});

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final String t = text;
    if (t.isEmpty) {
      return TextSpan(style: style, text: t);
    }
    final int firstNewline = t.indexOf('\n');
    if (firstNewline == -1) {
      return TextSpan(style: style?.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFF15224F)), text: t);
    }
    final String firstLine = t.substring(0, firstNewline);
    final String rest = t.substring(firstNewline);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: firstLine, style: style?.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFF15224F))),
        TextSpan(text: rest, style: style?.copyWith(height: 1.4, color: Colors.blueGrey.shade700)),
      ],
    );
  }
}

/// The sale order form: a new order, the order [saleOrderId] or job number [saleOrderNo]
/// (read from the Java `/api/sale-orders/edit`), or a new order raised from the enquiry
/// row [enquiry].
class SalesOrdersAdd extends StatelessWidget {
  final int saleOrderId;
  final int saleOrderNo;
  final Map<String, dynamic>? enquiry;

  const SalesOrdersAdd({super.key, this.saleOrderId = 0, this.saleOrderNo = 0, this.enquiry});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (ctx) => sl<SalesOrderAddBloc>(param1: ctx)
            ..add(StartupSalesOrderAdd(saleOrderId: saleOrderId, saleOrderNo: saleOrderNo, enquiry: enquiry)),
        ),
        // the sea freight card (FCL / LCL, containers): sent with the normal SAVE
        BlocProvider(
          create: (_) => SeaFreightCubit(sl.isRegistered<SeaFreightApi>() ? sl<SeaFreightApi>() : null)..loadJobTypes(),
        ),
      ],
      child: const _SalesOrderAddBody(),
    );
  }
}

class _SalesOrderAddBody extends StatefulWidget {
  const _SalesOrderAddBody();

  @override
  State<_SalesOrderAddBody> createState() => _SalesOrderAddBodyState();
}

class _SalesOrderAddBodyState extends State<_SalesOrderAddBody> with TickerProviderStateMixin {
  late TabController _tabController;

  /// The tabs this job type uses, in order (0 Job … 5 Forwarding). A vessel tab the job type does not use is not
  /// shown at all (owner 2026-12-05 "make it easy and simple": a TR job shows Job · Cargo · Address · FW).
  List<int> _shown = const [0, 1, 2, 3, 4, 5];

  final Map<String, TextEditingController> _controllers = {};

  // vessel suggestions under the Load / Off Vessel Name fields (change vessel-master-and-ptp-schedule)
  late final VesselSuggestCubit _loadingSuggest = VesselSuggestCubit(sl<VesselMasterApi>());
  late final VesselSuggestCubit _offSuggest = VesselSuggestCubit(sl<VesselMasterApi>());
  bool _suggestUsed = false;

  // Review before save (change sale-order-review-before-save): each box the review can point at is wrapped in an
  // anchor; Fix opens its tab, scrolls to it and outlines it for a moment.
  final Map<String, GlobalKey> _anchors = {};
  String? _flash;
  Timer? _flashTimer;

  /// A saved job as it was opened, for the review's "Changed" marks.
  SalesOrderAddLoaded? _original;

  TextEditingController _getController(String key, String stateValue) {
    if (!_controllers.containsKey(key)) {
      if (key.startsWith('addr_')) {
        _controllers[key] = BoldFirstLineTextController(text: stateValue);
      } else {
        _controllers[key] = TextEditingController(text: stateValue);
      }
    } else {
      final currentText = _controllers[key]!.text;
      if (currentText != stateValue) {
        _controllers[key]!.value = _controllers[key]!.value.copyWith(
          text: stateValue,
          selection: TextSelection.collapsed(offset: stateValue.length),
        );
      }
    }
    return _controllers[key]!;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(vsync: this, length: 6);
  }

  @override
  void dispose() {
    for (var c in _controllers.values) {
      c.dispose();


    }
    _tabController.dispose();
    _flashTimer?.cancel();
    if (_suggestUsed) {
      _loadingSuggest.close();
      _offSuggest.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final double height = MediaQuery.of(context).size.height;

    return MultiBlocListener(
      listeners: [
        // the sea freight card follows the job type and reads the job's saved values once
        BlocListener<SalesOrderAddBloc, SalesOrderAddState>(
          listenWhen: (prev, curr) =>
              curr is SalesOrderAddLoaded &&
              (prev is! SalesOrderAddLoaded ||
                  prev.jobTypeId != curr.jobTypeId ||
                  !identical(prev.loadedSeaFreight, curr.loadedSeaFreight)),
          listener: (context, state) {
            final s = state as SalesOrderAddLoaded;
            context.read<SeaFreightCubit>()
              ..setSaved(s.loadedSeaFreight)
              ..setJobType(s.jobTypeId);
          },
        ),
        // a picked PTP call would replace typed dates or SCN: ask first
        BlocListener<SalesOrderAddBloc, SalesOrderAddState>(
          listenWhen: (prev, curr) =>
              curr is SalesOrderAddLoaded &&
              curr.vesselFillQuestion != null &&
              (prev is! SalesOrderAddLoaded || prev.vesselFillQuestion != curr.vesselFillQuestion),
          listener: (context, state) => _askVesselFill(context, (state as SalesOrderAddLoaded).vesselFillQuestion!),
        ),
        // the typed name is close to a known vessel: ask once
        BlocListener<SalesOrderAddBloc, SalesOrderAddState>(
          listenWhen: (prev, curr) =>
              curr is SalesOrderAddLoaded &&
              curr.didYouMean != null &&
              (prev is! SalesOrderAddLoaded || prev.didYouMean != curr.didYouMean),
          listener: (context, state) => _askDidYouMean(context, (state as SalesOrderAddLoaded).didYouMean!),
        ),
        // after a boat pick: what was added to the items (or why not)
        BlocListener<SalesOrderAddBloc, SalesOrderAddState>(
          listenWhen: (prev, curr) =>
              curr is SalesOrderAddLoaded &&
              curr.boatNotice.isNotEmpty &&
              (prev is! SalesOrderAddLoaded || prev.boatNotice != curr.boatNotice),
          listener: (context, state) => toastMsg((state as SalesOrderAddLoaded).boatNotice, '', context),
        ),
        // before saving: a typed ETA or ETD unlike PTP's
        BlocListener<SalesOrderAddBloc, SalesOrderAddState>(
          listenWhen: (prev, curr) =>
              curr is SalesOrderAddLoaded &&
              curr.saveQuestion != null &&
              (prev is! SalesOrderAddLoaded || prev.saveQuestion != curr.saveQuestion),
          listener: (context, state) => _askSaveDate(context, (state as SalesOrderAddLoaded).saveQuestion!),
        ),
      ],
      child: BlocConsumer<SalesOrderAddBloc, SalesOrderAddState>(
      listenWhen: (prev, curr) {
        if (curr is SalesOrderAddLoaded) {
          return curr.isSaved || curr.savedMessage != null;
        }
        return false;
      },
      listener: (context, state) {
        if (state is SalesOrderAddLoaded) {
          if (state.savedMessage != null) {
            toastMsg(state.savedMessage!, '', context);
          }
          if (state.isSaved) {
            _afterSave(context, state);
          }
        }
      },
      builder: (context, state) {
        if (state is SalesOrderAddLoading || state is SalesOrderAddInitial) {
          return const Scaffold(
            backgroundColor: colour.surface,
            body: Center(child: SpinKitFoldingCube(color: colour.brand, size: 35)),
          );
        }

        if (state is SalesOrderAddError) {
          return Scaffold(
            backgroundColor: colour.surface,
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, color: colour.red, size: 48),
                const SizedBox(height: 12),
                Text(state.message, style: AppTypography.heading2(color: colour.textSub)),
              ]),
            ),
          );
        }

        if (state is! SalesOrderAddLoaded) return const SizedBox();
        _syncTabs(state);
        // the edit loads in one step: the first loaded state of a saved job is the job as it was opened
        if (_original == null && state.editId > 0) _original = state;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, resultVal) async {
            if (didPop) return;
            if (state.showSearch) return;
            final result = await ConfirmationMsgYesNo(context, "Are you Sure you want to Exit?");
            if (!context.mounted) return;
            if (result == true) Navigator.of(context).pop();
          },
          child: Scaffold(
            resizeToAvoidBottomInset: true,
            backgroundColor: colour.surface,
            appBar: _buildAppBar(context, state),
            drawer: const Menulist(),
            body: state.progress == false
                ? Center(child: SpinKitFoldingCube(color: colour.brand, size: 35))
                : _buildTabBody(context, state, width, height),
            bottomNavigationBar: _buildBottomNav(context, state),
          ),
        );
      },
    ),
    );
  }

  Future<void> _askVesselFill(BuildContext context, VesselFillQuestion q) async {
    final bloc = context.read<SalesOrderAddBloc>();
    final replace = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text("Use ${ownerForm(q.call.sourceLabel)} ${q.leg == VesselLeg.loading ? 'loading' : 'off'} vessel times?"),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final d in q.differing) Text('${d.field}: ${d.current} → ${d.ptp}'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep mine')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Use ${ownerForm(q.call.sourceLabel)}')),
        ],
      ),
    );
    bloc.add(VesselFillAnswered(replace ?? false));
  }

  /// The question before saving; either answer continues the save (save_date_checks.dart).
  Future<void> _askSaveDate(BuildContext context, PtpTimeQuestion q) async {
    final bloc = context.read<SalesOrderAddBloc>();
    final answer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(q.title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.message),
          const SizedBox(height: 8),
          for (final l in q.lines)
            Text(
              '${l.legLabel} ${l.label}: ${saveDateText(l.current)} → ${l.source} ${saveDateText(l.ptp)}'
              '${l.estimated ? ' (estimated)' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep my times')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(q.useText)),
        ],
      ),
    );
    bloc.add(SaveDateQuestionAnswered(answer ?? false));
  }

  Future<void> _askDidYouMean(BuildContext context, DidYouMean q) async {
    final bloc = context.read<SalesOrderAddBloc>();
    final use = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Did you mean ${q.name}?'),
        content: Text('You typed ${q.typed}.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep my spelling')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Use ${q.name}')),
        ],
      ),
    );
    bloc.add(DidYouMeanAnswered(use ?? false));
  }

  /// The Load / Off Vessel Name field: free typing as before, with suggestions under it.
  Widget _vesselField({required SalesOrderAddBloc bloc, required String leg, required String uniqueId, required String hint,
      required String value, required bool enabled, required String field}) {
    _suggestUsed = true;
    return _anchor(uniqueId, VesselNameField(
      key: ValueKey('vessel_field_$uniqueId'),
      controller: _getController(uniqueId, value),
      suggestions: leg == VesselLeg.loading ? _loadingSuggest : _offSuggest,
      leg: leg,
      port: () {
        final s = bloc.state;
        if (s is! SalesOrderAddLoaded) return '';
        return leg == VesselLeg.loading ? s.txtLPort : s.txtOPort;
      },
      enabled: enabled,
      onChanged: (v) => bloc.add(UpdateTextField(field, v)),
      onPicked: (vessel, call) => bloc.add(VesselPicked(leg, vessel, call: call)),
      onLeave: () => bloc.add(VesselFieldLeft(leg)),
      style: AppTypography.bodyLarge(color: colour.textMain),
      decoration: _inputDecoration(hint, enabled),
    ));
  }

  /// After a save: a job saved as cancelled with no reason yet is asked why (js2; "Later" skips), then a new form.
  Future<void> _afterSave(BuildContext context, SalesOrderAddLoaded state) async {
    if (state.editId > 0 && isCancelStatusLabel(state.txtJobStatus)) {
      await askCancelReasonIfNeeded(context,
          saleOrderId: state.editId, jobNo: JsonRead.string(state.loadedMaster['cNumberDisplay']));
    }
    if (!context.mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SalesOrdersAdd()));
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, SalesOrderAddLoaded state) {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Palette.blue700, Palette.blue400], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [BoxShadow(color: Color(0x551555F3), blurRadius: 12, offset: Offset(0, 4))],
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Sales Order', style: AppTypography.heading2(color: Colors.white)),
          Text(AppGlobals.storagenew.getString('Username') ?? '', style: AppTypography.bodySmall(color: Colors.white)),
          // js3: who handles this saved job; a leader taps it to move the job
          if (state.editId > 0) JobHandledByChip(saleOrderId: state.editId, light: true),
        ],
      ),
      bottom: _buildTabStrip(state),
      actions: [
        // History, Request FW and View list in a ⋮ menu; Save is the "Check and save" button at the bottom
        // (owner 2026-12-04: the four buttons did not fit a phone)
        PopupMenuButton<String>(
          tooltip: 'More',
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onSelected: (choice) {
            final jobNo = JsonRead.string(state.loadedMaster['cNumberDisplay']);
            switch (choice) {
              case 'history':
                showJobHistorySheet(context, saleOrderId: state.editId, jobNo: jobNo);
                break;
              case 'fw':
                showRequestForwardingSheet(context, saleOrderId: state.editId, jobNo: jobNo);
                break;
              case 'view':
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SaleOrderView()));
                break;
            }
          },
          itemBuilder: (_) => [
            // js1: the job's history (status changes, other changes, cancel reason); a saved job only
            PopupMenuItem(value: 'history', enabled: state.editId > 0,
                child: const ListTile(leading: Icon(Icons.history_rounded), title: Text('Job history'), contentPadding: EdgeInsets.zero)),
            // Customer Service asks the forwarding team for K1/K2/K3/K8 on a saved job (forwarding-requests-on-shared-java-api)
            PopupMenuItem(value: 'fw', enabled: state.editId > 0,
                child: const ListTile(leading: Icon(Icons.send_outlined), title: Text('Request forwarding'), contentPadding: EdgeInsets.zero)),
            PopupMenuItem(value: 'view', enabled: state.fieldPermission["VIEW"] == true,
                child: const ListTile(leading: Icon(Icons.list_alt_rounded), title: Text('Job list'), contentPadding: EdgeInsets.zero)),
          ],
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildTabBody(BuildContext context, SalesOrderAddLoaded state, double width, double height) {
    Widget tab(int i) => switch (i) {
          0 => _buildTab1(context, state, width, height),
          1 => _buildTab2(context, state, width, height),
          2 => _buildTab3(context, state, height),
          3 => _buildTab4(context, state, height),
          4 => _buildTab5(context, state, height),
          _ => _buildTab6(context, state, width, height),
        };
    return TabBarView(
      controller: _tabController,
      physics: const NeverScrollableScrollPhysics(),
      children: [for (final i in _shown) tab(i)],
    );
  }

  /// Rebuilds the tab controller when the job type shows or hides a vessel tab, staying on the same tab.
  void _syncTabs(SalesOrderAddLoaded state) {
    final shown = [
      ReviewTab.job,
      ReviewTab.cargo,
      if (state.visibleLoadingVessel) ReviewTab.loading,
      if (state.visibleOffVessel) ReviewTab.off,
      ReviewTab.address,
      ReviewTab.forwarding,
    ];
    if (listEquals(shown, _shown)) return;
    // stay on the same tab; a tab that is hidden now falls back to Job
    final at = shown.indexOf(_currentTab);
    final old = _tabController;
    _shown = shown;
    _tabController = TabController(vsync: this, length: shown.length, initialIndex: at < 0 ? 0 : at);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// The form tab (0 Job … 5 Forwarding) on screen now.
  int get _currentTab {
    final i = _tabController.index;
    return i >= 0 && i < _shown.length ? _shown[i] : ReviewTab.job;
  }

  /// Opens form tab [tab] (0 Job … 5 Forwarding) when this job type shows it.
  void _goTab(int tab) {
    final i = _shown.indexOf(tab);
    if (i >= 0) _tabController.animateTo(i);
  }

  /// The form's tabs, named like the web's (owner 2026-12-04: the icon-only bar was hard to read). A dot marks a
  /// tab with something to fix; a vessel tab this job type does not use is shown grey.
  static const List<String> _tabNames = ['Job', 'Cargo', 'Loading vessel', 'Off vessel', 'Address', 'Forwarding'];

  /// Short names on the tab strip so all six fit on a phone (owner 2026-12-05: Address and Forwarding were cut off).
  static const List<String> _tabShort = ['Job', 'Cargo', 'Loading', 'Off vessel', 'Address', 'Forwarding'];

  /// Each tab's icon on the tab bar.
  static const List<IconData> _tabIcons = [
    Icons.work_outline_rounded,
    Icons.inventory_2_outlined,
    Icons.directions_boat_outlined,
    Icons.anchor_rounded,
    Icons.place_outlined,
    Icons.assignment_turned_in_outlined,
  ];

  /// The tab bar (sale_order_tab_bar.dart): icon over the name, a pill behind the open tab, and a badge: red for a
  /// stop, orange for a check, green tick when the tab is filled. The Job tab is done when the save's needs are met.
  PreferredSizeWidget _buildTabStrip(SalesOrderAddLoaded state) {
    final review = _review(state);
    TabMark mark(int i) {
      final level = review.tabLevel(i);
      if (level == ReviewLevel.missing) return TabMark.fix;
      if (level == ReviewLevel.warning) return TabMark.check;
      final done = i == ReviewTab.job
          ? state.custId > 0 && state.jobTypeId > 0 && state.statusId > 0 && state.productViewList.isNotEmpty
          : review.tabFilled(i);
      return done ? TabMark.done : TabMark.none;
    }

    return SaleOrderTabBar(
      controller: _tabController,
      onTap: (_) => setState(() {}),
      items: [for (final i in _shown) SaleOrderTabItem(_tabShort[i], _tabIcons[i], mark: mark(i))],
    );
  }

  /// "Check and save": the whole job on one page with every date read back, then the form's own save.
  Widget _buildBottomNav(BuildContext context, SalesOrderAddLoaded state) {
    final canSave = state.fieldPermission["SAVE"] == true;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: colour.brand.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, -3))],
          border: const Border(top: BorderSide(color: colour.border, width: 1)),
        ),
        child: Row(children: [
          // back / next through the tabs, for one-hand filling
          // back / next through the tabs this job type uses, for one-hand filling
          IconButton.outlined(
            tooltip: 'Previous tab',
            onPressed: _stepTab(state, -1) == null ? null : () => setState(() => _goTab(_stepTab(state, -1)!)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: OutlinedButton(
              key: const Key('next-tab'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: _stepTab(state, 1) == null ? null : () => setState(() => _goTab(_stepTab(state, 1)!)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(_stepTab(state, 1) == null ? 'Last tab' : _tabNames[_stepTab(state, 1)!],
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              key: const Key('check-and-save'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                backgroundColor: canSave ? colour.brand : colour.textSub,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(state.editId > 0 ? 'Check and save' : 'Check and create', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              onPressed: () => _checkAndSave(context, state, canSave),
            ),
          ),
        ]),
      ),
    );
  }

  /// The review of the form as it is now (the job type's must-fill boxes, changes since a saved job was opened).
  SaveReview _review(SalesOrderAddLoaded state) => buildSaveReview(state,
      mustFill: mustFillNames(AppGlobals.JobTypeDetailsList.map((d) => (name: d.Description, mandatory: d.Mandatory))),
      original: _original);

  /// The form tab Back (-1) / Next (+1) opens; null at the end.
  int? _stepTab(SalesOrderAddLoaded state, int step) {
    final i = _tabController.index + step;
    return i >= 0 && i < _shown.length ? _shown[i] : null;
  }

  /// Fix on the review page: open [tab], scroll to the box [fieldId] and outline it for two seconds.
  Future<void> _jumpTo(int tab, String? fieldId) async {
    FocusScope.of(context).unfocus();
    setState(() => _goTab(tab));
    if (fieldId == null) return;
    // the tab slides in (about 300 ms) before its boxes can be scrolled to
    await Future<void>.delayed(const Duration(milliseconds: 360));
    if (!mounted) return;
    final box = _anchors[fieldId]?.currentContext;
    if (box == null || !box.mounted) return;
    await Scrollable.ensureVisible(box, alignment: 0.25, duration: const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _flash = fieldId);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  /// A box the review can point at; outlined while it is the one just jumped to. The outline is drawn over the box,
  /// so nothing moves.
  Widget _anchor(String id, Widget child) {
    final on = _flash == id;
    return AnimatedContainer(
      key: _anchors.putIfAbsent(id, () => GlobalKey(debugLabel: 'anchor_$id')),
      duration: const Duration(milliseconds: 250),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? Colors.orange.shade700 : Colors.transparent, width: 2.5),
      ),
      child: child,
    );
  }

  /// The charges hint request for the job as typed (the web's hintRequestOf); null until customer and job type.
  ChargesHintRequest? _hintRequest(SalesOrderAddLoaded s) => ChargesHintRequest.of(
        jobId: s.editId,
        customerId: s.custId,
        jobTypeId: s.jobTypeId,
        lPort: s.txtLPort,
        oPort: s.txtOPort,
        origin: s.txtOrigin,
        destination: s.txtDestination,
        vessel: s.txtLoadingVessel,
        saleDate: s.dtpSaleOrderdate,
        itemIds: [for (var i = 0; i < s.productViewList.length; i++) i < s.productIds.length ? s.productIds[i] : s.productViewList[i].ItemMasterRefId],
        weight: s.txtWeight,
        symbolId: JsonRead.integer(s.loadedMaster['symbolId']),
      );

  /// "Check and save": the review page; the job is saved only from there.
  Future<void> _checkAndSave(BuildContext context, SalesOrderAddLoaded state, bool canSave) async {
    if (!canSave) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You cannot save jobs with your role.')));
      return;
    }
    FocusScope.of(context).unfocus();
    final request = _hintRequest(state);
    final hintApi = sl.isRegistered<ChargesHintApi>() ? sl<ChargesHintApi>() : null;
    final choice = await showSaleOrderReview(
      context,
      _review(state),
      isNew: state.editId <= 0,
      headline: [state.txtCustomer, state.txtJobType, state.txtJobStatus].where((t) => t.trim().isNotEmpty).join(' · '),
      loadHint: request == null || hintApi == null ? null : () => hintApi.hint(request),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case ReviewFix(:final tabIndex, :final fieldId):
        await _jumpTo(tabIndex, fieldId);
      case ReviewSave():
        // sea freight: a new job must choose FCL or LCL; a wrong container no. stops the save
        final sea = context.read<SeaFreightCubit>();
        final problems = sea.problems(isNewJob: state.editId <= 0, blNo: state.txtBLCopy);
        if (problems.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problems.first)));
          return;
        }
        context.read<SalesOrderAddBloc>().add(SaveSalesOrderEvent(seaFreight: sea.request()));
    }
  }

  /// One thin header instead of the two top cards (owner 2026-12-05): job no + date, total, bill type. A new job's
  /// number is counted by the server when it is saved (job-number-from-server), so it is not shown before.
  Widget _jobHeader(BuildContext context, SalesOrderAddLoaded state, SalesOrderAddBloc bloc, Map<String, bool> fp, double width) {
    final date = DateTime.tryParse(state.dtpSaleOrderdate);
    final isNew = state.editId <= 0;
    final small = AppTypography.bodySmall(color: colour.textSub).copyWith(fontSize: 11);
    return Container(
      key: const Key('job-header'),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: colour.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(isNew ? 'New job' : 'Job no', style: small),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(isNew ? 'No. given on save' : state.txtJobNo, maxLines: 1,
                    style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
              ),
              if (date != null) Text(DateFormat('dd-MM-yyyy').format(date), style: small),
            ]),
          ),
          Expanded(
            flex: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total', style: small.copyWith(color: colour.red, fontWeight: FontWeight.bold)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(state.totalAmount.toStringAsFixed(2), maxLines: 1, style: AppTypography.heading2(color: colour.red)),
              ),
              if (state.invoiceNo.isNotEmpty)
                Text('Inv ${state.invoiceNo}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: Colors.green)),
            ]),
          ),
          Expanded(
            flex: 4,
            child: _styledDropdown<String>(value: state.dropdownValue, items: SalesOrderAddBloc.billType,
                enabled: fp["cmbBillType"] == true && !state.disabledBillType, onChanged: (v) => bloc.add(BillTypeChanged(v!))),
          ),
        ]),
        // the job's warehouse running numbers (owner 2026-11-17): CS can tell the customer the WR no
        if (state.editId > 0) JobWarehouseStrip(saleOrderId: state.editId),
        // the ZB paper of a saved job, as the web's button (change zb-paper-in-app)
        if (state.editId > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              key: const Key('zb-paper-button'),
              onPressed: () => showZbPaperSheet(context,
                  saleOrderId: state.editId, jobNo: JsonRead.string(state.loadedMaster['cNumberDisplay'])),
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text('ZB paper'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ),
      ]),
    );
  }

  /// Customers picked last on this phone (this session), listed first in the customer sheet.
  static final List<String> _recentCustomers = [];

  /// The job type's statuses as the job's path (status_steps.dart): a tick for a passed step, the step number
  /// otherwise; "Now" / "Next step" under the label. Z-CANCEL and TBA are not steps.
  List<PickOption<JobAllStatusModel>> _statusOptions(int currentId) {
    final steps = statusSteps(AppGlobals.JobAllStatusList, currentId);
    return [
      for (final st in AppGlobals.JobAllStatusList)
        () {
          final step = steps[st.Status];
          final note = switch (step?.state) {
            JobStepState.now => 'Now',
            JobStepState.next => 'Next step',
            JobStepState.done => 'Done',
            _ => isOffPath(st.StatusName) ? 'Not a step' : null,
          };
          return PickOption(st, st.StatusName,
              note: note,
              leading: step == null
                  ? null
                  : step.state == JobStepState.done
                      ? const Icon(Icons.check_rounded, size: 18, color: colour.green)
                      : Text('${step.step}', style: AppTypography.bodySmall(color: colour.brand).copyWith(fontWeight: FontWeight.w800)));
        }(),
    ];
  }

  /// The quick path on the Job tab: what the save needs, ticked when filled; a tap jumps to the box.
  Widget _toSaveStrip(SalesOrderAddLoaded s) {
    final needs = [
      ('Customer', s.custId > 0, 'search_customer'),
      ('Job type', s.jobTypeId > 0, 'search_jobtype'),
      ('Job status', s.statusId > 0, 'search_jobstatus'),
      ('Items', s.productViewList.isNotEmpty, kItemsFieldId),
    ];
    final left = needs.where((n) => !n.$2).length;
    return Container(
      key: const Key('to-save-strip'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: left == 0 ? colour.green.withValues(alpha: 0.08) : colour.brandLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: left == 0 ? colour.green.withValues(alpha: 0.4) : colour.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(left == 0 ? 'Ready: tap Check to review the job' : 'To save: $left left',
            style: AppTypography.bodySmall(color: left == 0 ? colour.green : colour.brandDark).copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (label, done, id) in needs)
            ActionChip(
              key: Key('to-save-$label'),
              visualDensity: VisualDensity.compact,
              backgroundColor: Colors.white,
              side: BorderSide(color: done ? colour.green.withValues(alpha: 0.5) : colour.border),
              avatar: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 18, color: done ? colour.green : colour.textSub),
              label: Text(label, style: AppTypography.bodySmall(color: done ? colour.green : colour.textMain)),
              onPressed: () => _jumpTo(ReviewTab.job, id),
            ),
        ]),
      ]),
    );
  }

  // ════════════════════════════════════════════════════
  // TAB 1
  // ════════════════════════════════════════════════════
  Widget _buildTab1(BuildContext context, SalesOrderAddLoaded state, double width, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      _toSaveStrip(state),
      const SizedBox(height: 10),
      _jobHeader(context, state, bloc, fp, width),
      const SizedBox(height: 10),
      _sectionCard(children: [
        _searchField(
          hint: "Customer Name", uniqueId: 'search_customer', value: state.txtCustomer, enabled: fp["txtCustomer"] == true,
          // a search sheet over the form instead of another page (owner 2026-12-05)
          onSearch: () async {
            final picked = await showPickSheet<CustomerModel>(
              context,
              title: 'Customer',
              searchHint: 'Type the customer name or code',
              autofocus: true,
              icon: Icons.business_rounded,
              options: () => [for (final c in AppGlobals.CustomerList) PickOption(c, c.AccountName)],
              refresh: () => sl<LegacyApiRepository>().SelectCustomer(context),
              selected: (c) => c.Id == state.custId,
              recent: _recentCustomers,
            );
            if (picked != null) {
              _recentCustomers
                ..remove(picked.AccountName)
                ..insert(0, picked.AccountName);
              if (_recentCustomers.length > 5) _recentCustomers.removeLast();
              bloc.add(CustomerSelected(picked.AccountName, picked.Id));
            }
          },
          onClear: () => bloc.add(CustomerSelected('', 0)),
        ),
        _gap(),
        // The customer's own customer (Daikin on a CIVA job); optional.
        _searchField(
          hint: "End Customer (optional)", uniqueId: 'search_end_customer', value: state.txtEndCustomer,
          enabled: fp["txtCustomer"] == true && state.custId > 0,
          onSearch: () async {
            final picked = await showEndCustomerSheet(context, customerId: state.custId, customerName: state.txtCustomer);
            if (picked != null) bloc.add(EndCustomerSelected(picked.name, picked.id));
          },
          onClear: () => bloc.add(EndCustomerSelected('', 0)),
        ),
        _gap(),
        _searchField(
          hint: "Job Type", uniqueId: 'search_jobtype', value: state.txtJobType, enabled: fp["txtJobType"] == true,
          onSearch: () async {
            final picked = await showPickSheet<JobTypeModel>(
              context,
              title: 'Job type',
              searchHint: 'Search job type',
              icon: Icons.work_outline_rounded,
              options: () => [for (final t in AppGlobals.JobTypeList) PickOption(t, t.Name)],
              refresh: () => sl<LegacyApiRepository>().SelectJobType(context),
              selected: (t) => t.Id == state.jobTypeId,
            );
            if (picked != null) bloc.add(JobTypeSelected(picked.Name, picked.Id));
          },
          onClear: () => bloc.add(JobTypeSelected('', 0)),
        ),
        _gap(),
        _searchField(
          hint: "Job Status", uniqueId: 'search_jobstatus', value: state.txtJobStatus, enabled: fp["txtJobStatus"] == true && state.txtJobType.isNotEmpty,
          onSearch: () async {
            final picked = await showPickSheet<JobAllStatusModel>(
              context,
              title: 'Job status',
              searchHint: 'Search status',
              icon: Icons.flag_outlined,
              options: () => _statusOptions(state.statusId),
              selected: (st) => st.Status == state.statusId,
            );
            if (picked != null) bloc.add(JobStatusSelected(picked.StatusName, picked.Status));
          },
          onClear: () => bloc.add(JobStatusSelected('', 0)),
        ),
        // the sea freight card under the status, so the status is not pushed below the screen (owner 2026-12-05)
        // FCL / LCL and containers, only for sea freight import / export job types
        SeaFreightCard(isNewJob: state.editId <= 0, enabled: fp["txtJobType"] == true, blNo: state.txtBLCopy),
      ]),
      const SizedBox(height: 10),
      // items (owner 2026-12-05 "easy to add and remove, like the web"): a card per line, tap to change, bin to
      // remove (with Undo), and Add item opens a product search then a card with the rate filled in
      _anchor(kItemsFieldId, Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Items & charges${state.productViewList.isEmpty ? '' : ' (${state.productViewList.length})'}',
                style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
            if (state.productViewList.isNotEmpty)
              Text('Total ${state.totalAmount.toStringAsFixed(2)}', style: AppTypography.bodySmall(color: colour.textSub)),
          ]),
        ),
        FilledButton.tonalIcon(
          key: const Key('add-item'),
          style: FilledButton.styleFrom(backgroundColor: colour.brandLight, foregroundColor: colour.brand,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: fp["addProduct"] == true ? () => _itemFlow(context) : null,
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('Add item'),
        ),
      ])),
      ...state.poPendingRemarks.map((e) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(e, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13)),
      )),
      // TR fill from the quotation (change qp1-tr-fill)
      TrQuoteNoteCard(
        note: state.trQuote, lines: state.productViewList, productIds: state.productIds,
        onUndo: () => bloc.add(TrQuoteUndo()), onUse: ([rate]) => bloc.add(TrQuoteUse(rate)),
        onAddExtra: (id, rate, name) => bloc.add(TrQuoteAddExtra(id, rate, name)),
      ),
      const SizedBox(height: 8),
      if (state.productViewList.isEmpty)
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: fp["addProduct"] == true ? () => _itemFlow(context) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colour.border, width: 1.5),
            ),
            child: Column(children: [
              const Icon(Icons.add_shopping_cart_rounded, color: colour.brand),
              const SizedBox(height: 4),
              Text('No items yet: tap to add the first one', style: AppTypography.bodySmall(color: colour.textSub)),
            ]),
          ),
        )
      else
        for (var i = 0; i < state.productViewList.length; i++) _itemCard(context, state, i),
      const SizedBox(height: 10),
      _sectionCard(children: [
        _editField(
          uniqueId: 'txt_remarks', hint: 'Remarks', value: state.txtRemarks, enabled: fp["txtRemarks"] == true,
          onChanged: (v) => bloc.add(UpdateTextField('txtRemarks', v)), minLines: 2, maxLines: 4,
        ),
        _gap(),
        _editField(
          uniqueId: 'txt_dodescription', hint: 'DO Description', value: state.txtDoDescription, enabled: fp["txtDoDescription"] == true,
          onChanged: (v) => bloc.add(UpdateTextField('txtDoDescription', v)), minLines: 3, maxLines: 5, keyboardType: TextInputType.multiline,
        ),
      ]),
    ]);
  }

  Widget _buildTab2(BuildContext context, SalesOrderAddLoaded state, double width, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      _sectionCard(children: [
        _searchField(
          hint: "Commodity Type", uniqueId: 'search_commodity', value: state.txtCommodityType, enabled: fp["txtCommodityType"] == true,
          onSearch: () async {
            final navResult1 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const CommodityType(Searchby: 1, SearchId: 0))); if (navResult1 != null) { AppGlobals.SelectedCommodityName = navResult1; }
if (navResult1 != null) { AppGlobals.SelectedCommodityName = navResult1; }

            if (AppGlobals.SelectedCommodityName.isNotEmpty) {
              bloc.add(CommoditySelected(AppGlobals.SelectedCommodityName));
              AppGlobals.SelectedCommodityName = "";
            }
          },
          onClear: () => bloc.add(CommoditySelected('')),
        ),
        _gap(),
        _editField(uniqueId: 'txt_weight', hint: 'Weight', value: state.txtWeight, enabled: fp["txtWeight"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtWeight', v))),
        _gap(),
        _editField(uniqueId: 'txt_quantity', hint: 'Quantity', value: state.txtQuantity, enabled: fp["txtQuantity"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtQuantity', v))),
        _gap(),
        if (!state.visibleGC)
          _editField(uniqueId: 'txt_trucksize', hint: 'Truck Size', value: state.txtTruckSize, enabled: fp["txtTruckSize"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtTruckSize', v)))
        else
          Row(children: [
            Expanded(flex: 2, child: _labelText('Truck Size')),
            const SizedBox(width: 10),
            Expanded(flex: 5, child: _styledDropdown<String>(value: state.dropdownValueTruckSize, items: SalesOrderAddBloc.truckSizeList, enabled: true, onChanged: (v) => bloc.add(UpdateDropdown('dropdownValueTruckSize', v)))),
          ]),
        // the day the customer asks the clearance for; also shown when the job already holds one
        if (state.visibleClearanceDate || state.clearanceDate.isNotEmpty) ...[
          _gap(),
          Row(children: [
            Expanded(flex: 2, child: _labelText('Clearance Date')),
            const SizedBox(width: 10),
            Expanded(
              flex: 5,
              child: KeyedSubtree(
                key: const ValueKey('clearance_date'),
                child: _dateTapBox(
                  date: state.clearanceDate.isEmpty ? 'Select date' : clearanceDayText(state.clearanceDate),
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.tryParse(state.clearanceDate) ?? now,
                      firstDate: DateTime(now.year - 2),
                      lastDate: DateTime(now.year + 3),
                    );
                    if (picked != null) bloc.add(ClearanceDateSelected(DateFormat('yyyy-MM-dd').format(picked)));
                  },
                ),
              ),
            ),
            if (state.clearanceDate.isNotEmpty)
              IconButton(
                tooltip: 'Clear the Clearance Date',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => bloc.add(ClearanceDateSelected('')),
              ),
          ]),
        ],
        if (state.visibleAWBNo) ...[
          _gap(), _editField(uniqueId: 'txt_awbno', hint: 'AWB NO', value: state.txtAWBNo, enabled: fp["txtAWBNo"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtAWBNo', v))),
        ],
        // sea freight jobs always show the job's own BL Copy box: it is must once FCL / LCL is chosen
        if (state.visibleBLCopy || context.watch<SeaFreightCubit>().state.mode != null) ...[
          _gap(), _editField(uniqueId: 'txt_blcopy',
              hint: context.watch<SeaFreightCubit>().state.draft.freightLoad.isNotEmpty &&
                      context.watch<SeaFreightCubit>().state.mode != null
                  ? 'BL Copy *'
                  : 'BL Copy',
              value: state.txtBLCopy, enabled: fp["txtBLCopy"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtBLCopy', v))),
        ],
        _gap(),
        _searchField(
          hint: "Cargo", uniqueId: 'search_cargo', value: state.txtCargo, enabled: fp["txtCargo"] == true,
          onSearch: () async {
            final navResult2 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const CargoStatus(Searchby: 1, SearchId: 0)));
if (navResult2 != null) { AppGlobals.SelectedCargoName = navResult2; }

            if (AppGlobals.SelectedCargoName.isNotEmpty) {
              bloc.add(CargoSelected(AppGlobals.SelectedCargoName));
              AppGlobals.SelectedCargoName = "";
            }
          },
          onClear: () => bloc.add(CargoSelected('')),
        ),
        _gap(),
        _editField(uniqueId: 'txt_ptwno', hint: 'PTW No', value: state.txtPTWNo, enabled: fp["txtPTWNo"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtPTWNo', v))),
      ]),
    ]);
  }


  Widget _buildTab3(BuildContext context, SalesOrderAddLoaded state, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      _sectionCard(children: [
        ..._vesselStatus(bloc, off: false, value: state.loadVesselStatus, enabled: fp["txtLPort"] == true),
        ..._berthOrBoat(bloc, off: false, choice: state.loadBy, boatName: state.boatName, enabled: fp["txtLPort"] == true),
        if (state.visibleLETA) ...[ _dateCheckRow(context: context, label: "ETA", dateStr: state.dtpLETAdate, checkValue: state.checkBoxValueLETA, checkKey: 'checkBoxValueLETA', dateKey: 'dtpLETAdate', enabled: fp["chkLETA"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleLETB) ...[ _dateCheckRow(context: context, label: "ETB", dateStr: state.dtpLETBdate, checkValue: state.checkBoxValueLETB, checkKey: 'checkBoxValueLETB', dateKey: 'dtpLETBdate', enabled: fp["chkLETB"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleLETD) ...[ _dateCheckRow(context: context, label: "ETD", dateStr: state.dtpLETDdate, checkValue: state.checkBoxValueLETD, checkKey: 'checkBoxValueLETD', dateKey: 'dtpLETDdate', enabled: fp["chkLETD"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleFlightTime) ...[ _dateCheckRow(context: context, label: "Flight Time", dateStr: state.dtpFlightTimedate, checkValue: state.checkBoxValueFlightTime, checkKey: 'checkBoxValueFlightTime', dateKey: 'dtpFlightTimedate', enabled: fp["chkFlightTime"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleLShippingAgent) ...[
          _searchField(
            hint: "Shipping Agent", uniqueId: 'search_l_shippingagent', value: state.txtLAgentCompany, enabled: fp["txtLAgentCompany"] == true,
            onSearch: () async {
              final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentCompany(Searchby: 1, SearchId: 0))); if (r != null) { AppGlobals.SelectAgentCompanyList = r; }
              if (r != null) {
                bloc.add(LAgentCompanySelected(AppGlobals.SelectAgentCompanyList.Name, AppGlobals.SelectAgentCompanyList.Id));
                AppGlobals.SelectAgentCompanyList = AgentCompanyModel.Empty();
              }
            },
            onClear: () => bloc.add(LAgentCompanySelected('', 0)),
          ), _gap(),
        ],
        if (state.visibleLAgentName) ...[
          _searchField(
            hint: "Agent Name", uniqueId: 'search_l_agentname', value: state.txtLAgentName, enabled: fp["txtLAgentName"] == true && state.txtLAgentCompany.isNotEmpty,
            onSearch: () async {
              final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => Agent(Searchby: 1, SearchId: 0, AgentCompanyId: state.lAgentCompanyId))); if (r != null) { AppGlobals.SelectAgentAllList = r; }
              if (r != null) {
                bloc.add(LAgentSelected(AppGlobals.SelectAgentAllList.AgentName, AppGlobals.SelectAgentAllList.Id));
                AppGlobals.SelectAgentAllList = AgentModel.Empty();
              }
            },
            onClear: () => bloc.add(LAgentSelected('', 0)),
          ), _gap(),
        ],
        if (state.visibleLScn) ...[ _editField(uniqueId: 'txt_l_scn', hint: 'SCN', value: state.txtLSCN, enabled: fp["txtLSCN"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtLSCN', v))), _gap() ],
        if (state.visibleLoadingVessel) ...[ _vesselField(bloc: bloc, leg: VesselLeg.loading, uniqueId: 'txt_loadingvessel', hint: 'Loading Vessel Name', value: state.txtLoadingVessel, enabled: fp["txtLoadingVessel"] == true, field: 'txtLoadingVessel'), _gap() ],
        if (state.visibleLPort) ...[
          _searchField(
            hint: "Port", uniqueId: 'search_l_port', value: state.txtLPort, enabled: fp["txtLPort"] == true,
            onSearch: () async {
              final navResult3 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Port(Searchby: 1, SearchId: 0)));
if (navResult3 != null) { AppGlobals.SelectedPortName = navResult3; }

              if (AppGlobals.SelectedPortName.isNotEmpty) {
                bloc.add(LPortSelected(AppGlobals.SelectedPortName));
                AppGlobals.SelectedPortName = "";
              }
            },
            onClear: () => bloc.add(LPortSelected('')),
          ), _gap(),
        ],
        if (state.visibleLVesselType)
          _searchField(
            hint: "Vessel Type", uniqueId: 'search_l_vesseltype', value: state.txtLVesselType, enabled: fp["txtLVesselType"] == true,
            onSearch: () async {
              final navResult4 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const VesselType(Searchby: 1, SearchId: 0)));
if (navResult4 != null) { AppGlobals.SelectedVesselTypeName = navResult4; }

              if (AppGlobals.SelectedVesselTypeName.isNotEmpty) {
                bloc.add(LVesselTypeSelected(AppGlobals.SelectedVesselTypeName));
                AppGlobals.SelectedVesselTypeName = "";
              }
            },
            onClear: () => bloc.add(LVesselTypeSelected('')),
          ),
      ]),
    ]);
  }

  Widget _buildTab4(BuildContext context, SalesOrderAddLoaded state, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      _sectionCard(children: [
        ..._vesselStatus(bloc, off: true, value: state.offVesselStatus, enabled: fp["txtOPort"] == true),
        ..._berthOrBoat(bloc, off: true, choice: state.offLoadBy, boatName: state.offBoatName, enabled: fp["txtOPort"] == true),
        if (state.visibleOETA) ...[ _dateCheckRow(context: context, label: "ETA", dateStr: state.dtpOETAdate, checkValue: state.checkBoxValueOETA, checkKey: 'checkBoxValueOETA', dateKey: 'dtpOETAdate', enabled: fp["chkOETA"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleOETB) ...[ _dateCheckRow(context: context, label: "ETB", dateStr: state.dtpOETBdate, checkValue: state.checkBoxValueOETB, checkKey: 'checkBoxValueOETB', dateKey: 'dtpOETBdate', enabled: fp["chkLETB"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleOETD) ...[ _dateCheckRow(context: context, label: "ETD", dateStr: state.dtpOETDdate, checkValue: state.checkBoxValueOETD, checkKey: 'checkBoxValueOETD', dateKey: 'dtpOETDdate', enabled: fp["chkLETD"] == true, bloc: bloc, showTime: true), _gap() ],
        if (state.visibleOShippingAgent) ...[
          _searchField(
            hint: "Shipping Agent", uniqueId: 'search_o_shippingagent', value: state.txtOAgentCompany, enabled: fp["txtOAgentCompany"] == true,
            onSearch: () async {
              final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentCompany(Searchby: 1, SearchId: 0))); if (r != null) { AppGlobals.SelectAgentCompanyList = r; }
              if (r != null) {
                bloc.add(OAgentCompanySelected(AppGlobals.SelectAgentCompanyList.Name, AppGlobals.SelectAgentCompanyList.Id));
                AppGlobals.SelectAgentCompanyList = AgentCompanyModel.Empty();
              }
            },
            onClear: () => bloc.add(OAgentCompanySelected('', 0)),
          ), _gap(),
        ],
        if (state.visibleOAgentName) ...[
          _searchField(
            hint: "Agent Name", uniqueId: 'search_o_agentname', value: state.txtOAgentName, enabled: fp["txtOAgentName"] == true && state.txtOAgentCompany.isNotEmpty,
            onSearch: () async {
              final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => Agent(Searchby: 1, SearchId: 0, AgentCompanyId: state.oAgentCompanyId))); if (r != null) { AppGlobals.SelectAgentAllList = r; }
              if (r != null) {
                bloc.add(OAgentSelected(AppGlobals.SelectAgentAllList.AgentName, AppGlobals.SelectAgentAllList.Id));
                AppGlobals.SelectAgentAllList = AgentModel.Empty();
              }
            },
            onClear: () => bloc.add(OAgentSelected('', 0)),
          ), _gap(),
        ],
        if (state.visibleOScn) ...[ _editField(uniqueId: 'txt_o_scn', hint: 'SCN', value: state.txtOSCN, enabled: fp["txtOSCN"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtOSCN', v))), _gap() ],
        if (state.visibleOffVessel) ...[ _vesselField(bloc: bloc, leg: VesselLeg.off, uniqueId: 'txt_offvessel', hint: 'Off Vessel Name', value: state.txtOffVessel, enabled: fp["txtOffVessel"] == true, field: 'txtOffVessel'), _gap() ],
        if (state.visibleOPort) ...[
          _searchField(
            hint: "Port", uniqueId: 'search_o_port', value: state.txtOPort, enabled: fp["txtOPort"] == true,
            onSearch: () async {
              final navResult5 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Port(Searchby: 1, SearchId: 0)));
if (navResult5 != null) { AppGlobals.SelectedPortName = navResult5; }

              if (AppGlobals.SelectedPortName.isNotEmpty) {
                bloc.add(OPortSelected(AppGlobals.SelectedPortName));
                AppGlobals.SelectedPortName = "";
              }
            },
            onClear: () => bloc.add(OPortSelected('')),
          ), _gap(),
        ],
        if (state.visibleOVesselType)
          _searchField(
            hint: "Vessel Type", uniqueId: 'search_o_vesseltype', value: state.txtOVesselType, enabled: fp["txtOVesselType"] == true,
            onSearch: () async {
              final navResult6 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const VesselType(Searchby: 1, SearchId: 0)));
if (navResult6 != null) { AppGlobals.SelectedVesselTypeName = navResult6; }

              if (AppGlobals.SelectedVesselTypeName.isNotEmpty) {
                bloc.add(OVesselTypeSelected(AppGlobals.SelectedVesselTypeName));
                AppGlobals.SelectedVesselTypeName = "";
              }
            },
            onClear: () => bloc.add(OVesselTypeSelected('')),
          ),
      ]),
    ]);
  }

  Widget _buildTab5(BuildContext context, SalesOrderAddLoaded state, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      _sectionCard(children: [
        _dateCheckRow(context: context, label: "PickUp Date", dateStr: state.dtpPickUpdate, checkValue: state.checkBoxValuePickUp, checkKey: 'checkBoxValuePickUp', dateKey: 'dtpPickUpdate', enabled: fp["chkPickup"] == true, bloc: bloc, showTime: true), _gap(),
        _dateCheckRow(context: context, label: "Delivery Date", dateStr: state.dtpDeliverydate, checkValue: state.checkBoxValueDelivery, checkKey: 'checkBoxValueDelivery', dateKey: 'dtpDeliverydate', enabled: fp["chkDelivery"] == true, bloc: bloc, showTime: true), _gap(),
        _dateCheckRow(context: context, label: "WH Entry", dateStr: state.dtpWHEntrydate, checkValue: state.checkBoxValueWHEntry, checkKey: 'checkBoxValueWHEntry', dateKey: 'dtpWHEntrydate', enabled: fp["chkWareHouseEntry"] == true, bloc: bloc, showTime: true), _gap(),
        _dateCheckRow(context: context, label: "WH Exit", dateStr: state.dtpWHExitdate, checkValue: state.checkBoxValueWHExit, checkKey: 'checkBoxValueWHExit', dateKey: 'dtpWHExitdate', enabled: fp["chkWareHouseExit"] == true, bloc: bloc, showTime: true),
      ]),
      const SizedBox(height: 10),
      if (state.visibleOrigin || state.visibleDestination)
        _sectionCard(children: [
          if (state.visibleOrigin && !state.visibleGC) ...[ _editField(uniqueId: 'txt_origin_normal', hint: 'Origin', value: state.txtOrigin, enabled: fp["txtOrigin"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtOrigin', v))), _gap() ],
          if (state.visibleDestination && !state.visibleGC) ...[ _editField(uniqueId: 'txt_dest_normal', hint: 'Destination', value: state.txtDestination, enabled: fp["txtDestination"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtDestination', v))), _gap() ],
          if (state.visibleGC) ...[
            _searchField(
              hint: "Origin", uniqueId: 'search_origin_gc', value: state.txtOrigin, enabled: fp["txtOrigin"] == true,
              onSearch: () async {
                final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Location(Searchby: 1, SearchId: 0))); if (r != null) { AppGlobals.SelectLocationList = r; }
                if (r != null) {
                  bloc.add(OriginSelected(AppGlobals.SelectLocationList.Location, AppGlobals.SelectLocationList.Id));
                  AppGlobals.SelectLocationList = LocationModel.Empty();
                }
              },
              onClear: () => bloc.add(OriginSelected('', 0)),
            ), _gap(),
            _searchField(
              hint: "Destination", uniqueId: 'search_dest_gc', value: state.txtDestination, enabled: fp["txtDestination"] == true,
              onSearch: () async {
                final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Location(Searchby: 1, SearchId: 0))); if (r != null) { AppGlobals.SelectLocationList = r; }
                if (r != null) {
                  bloc.add(DestinationSelected(AppGlobals.SelectLocationList.Location, AppGlobals.SelectLocationList.Id));
                  AppGlobals.SelectLocationList = LocationModel.Empty();
                }
              },
              onClear: () => bloc.add(DestinationSelected('', 0)),
            ),
          ],
        ]),
      const SizedBox(height: 10),
      _addressCard(
        title: 'PickUp Address',
        addressValue: state.txtPickUpAddress,
        qtyValue: state.txtPickUpQuantity,
        weightValue: state.txtPickUpWeight, // <-- PUDHU STATE VALUE
        addressEnabled: fp["txtPickUpAddress"] == true,
        qtyEnabled: fp["txtPickUpQuantity"] == true,
        weightEnabled: true, // Enable weight by default or use fp["txtPickUpWeight"]
        addressUniqueId: 'addr_pickup',
        qtyUniqueId: 'qty_pickup',
        weightUniqueId: 'wt_pickup', // <-- PUDHU ID
        onAddressChanged: (v) => bloc.add(UpdateTextField('txtPickUpAddress', v)),
        onQtyChanged: (v) => bloc.add(UpdateTextField('txtPickUpQuantity', v)),
        onWeightChanged: (v) => bloc.add(UpdateTextField('txtPickUpWeight', v)),
        onSearch: () async {
            final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressList(Searchby: 1, SearchId: 0)));
          if (!context.mounted) return;
          if (r != null && r.toString().isNotEmpty) {
            final details = await sl<SalesOrderAddRepository>().selectAddressDetails(r.toString());
            List<AddressDetailsModel> parsedDetails = details;
            if (!context.mounted) return;
            if (parsedDetails.isNotEmpty) {
              final d = parsedDetails[0];
              final parts = <String>[];
              if (d.Name.isNotEmpty) parts.add(d.Name);
              if (d.Address.isNotEmpty) parts.add(d.Address);
              if (d.Phone.isNotEmpty) parts.add('Phone: ${d.Phone}');
              bloc.add(PickUpAddressSelected(parts.join('\n')));
            }
          }
          },
        onClear: () => bloc.add(PickUpAddressSelected('')),
        onList: () => _showPickUpList(context, state),
        onAdd: () => bloc.add(AddPickUpAddress()),
      ),
      const SizedBox(height: 10),
      _addressCard(
        title: 'Delivery Address',
        addressValue: state.txtDeliveryAddress,
        qtyValue: state.txtDeliveryQuantity,
        weightValue: state.txtDeliveryWeight,
        addressEnabled: fp["txtDeliveryAddress"] == true,
        qtyEnabled: fp["txtDeliveryQuantity"] == true,
        weightEnabled: true,
        addressUniqueId: 'addr_delivery',
        qtyUniqueId: 'qty_delivery',
        weightUniqueId: 'wt_delivery',
        onAddressChanged: (v) => bloc.add(UpdateTextField('txtDeliveryAddress', v)),
        onQtyChanged: (v) => bloc.add(UpdateTextField('txtDeliveryQuantity', v)),
        onWeightChanged: (v) => bloc.add(UpdateTextField('txtDeliveryWeight', v)),
        onSearch: () async {
            final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressList(Searchby: 1, SearchId: 0)));
          if (!context.mounted) return;
          if (r != null && r.toString().isNotEmpty) {
            final details = await sl<SalesOrderAddRepository>().selectAddressDetails(r.toString());
            List<AddressDetailsModel> parsedDetails = details;
            if (!context.mounted) return;
            if (parsedDetails.isNotEmpty) {
              final d = parsedDetails[0];
              final parts = <String>[];
              if (d.Name.isNotEmpty) parts.add(d.Name);
              if (d.Address.isNotEmpty) parts.add(d.Address);
              if (d.Phone.isNotEmpty) parts.add('Phone: ${d.Phone}');
              bloc.add(DeliveryAddressSelected(parts.join('\n')));
            }
          }
          },
        onClear: () => bloc.add(DeliveryAddressSelected('')),
        onList: () => _showDeliveryList(context, state),
        onAdd: () => bloc.add(AddDeliveryAddress()),
      ),
      const SizedBox(height: 10),
      _sectionCard(children: [
        _sectionLabel('Warehouse Address'), _gap(),
        _addressMultiField(
          hint: 'Warehouse Address', uniqueId: 'addr_warehouse', value: state.txtWarehouseAddress, enabled: fp["txtWarehouseAddress"] == true,
          onChanged: (v) => bloc.add(UpdateTextField('txtWarehouseAddress', v)),
          onSearch: () async {
              final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressList(Searchby: 1, SearchId: 0)));
            if (!context.mounted) return;
            if (r != null && r.toString().isNotEmpty) {
              final details = await sl<SalesOrderAddRepository>().selectAddressDetails(r.toString());
              List<AddressDetailsModel> parsedDetails = details;
              if (!context.mounted) return;
              if (parsedDetails.isNotEmpty) {
                final d = parsedDetails[0];
                final parts = <String>[];
                if (d.Name.isNotEmpty) parts.add(d.Name);
                if (d.Address.isNotEmpty) parts.add(d.Address);
                if (d.Phone.isNotEmpty) parts.add('Phone: ${d.Phone}');
                bloc.add(WarehouseAddressSelected(parts.join('\n')));
              }
            }
            },
          onClear: () => bloc.add(WarehouseAddressSelected('')),
        ),
      ]),
    ]);
  }


  Widget _buildTab6(BuildContext context, SalesOrderAddLoaded state, double width, double height) {
    final bloc = context.read<SalesOrderAddBloc>();
    final fp = state.fieldPermission;

    return _tabScroll(children: [
      if (state.visibleFORWARDING) ...[
        _fwCard(context, bloc, state, fp, fwNum: 1, visible: state.visibleFW1, dropValue: state.dropdownValueFW1, dropKey: 'dropdownValueFW1', dateStr: state.dtpFW1date, checkValue: state.checkBoxValueFW1, checkKey: 'checkBoxValueFW1', dateKey: 'dtpFW1date', smkValue: state.txtSmk1, smkKey: 'txtSmk1', enRef: state.txtENRef1, enKey: 'txtENRef1', exRef: state.txtExRef1, exKey: 'txtExRef1', sealEmpValue: state.txtSealByEmp1, breakEmpValue: state.txtBreakByEmp1, s1Value: state.txtForwarding1S1, s1Key: 'txtForwarding1S1', s2Value: state.txtForwarding1S2, s2Key: 'txtForwarding1S2', toggleEvent: ToggleFW1(), sealEvent: (n, id) => SealEmp1Selected(n, id), breakEvent: (n, id) => SealEmp1Selected(n, id, isBreak: true), width: width),
        const SizedBox(height: 10),
        _fwCard(context, bloc, state, fp, fwNum: 2, visible: state.visibleFW2, dropValue: state.dropdownValueFW2, dropKey: 'dropdownValueFW2', dateStr: state.dtpFW2date, checkValue: state.checkBoxValueFW2, checkKey: 'checkBoxValueFW2', dateKey: 'dtpFW2date', smkValue: state.txtSmk2, smkKey: 'txtSmk2', enRef: state.txtENRef2, enKey: 'txtENRef2', exRef: state.txtExRef2, exKey: 'txtExRef2', sealEmpValue: state.txtSealByEmp2, breakEmpValue: state.txtBreakByEmp2, s1Value: state.txtForwarding2S1, s1Key: 'txtForwarding2S1', s2Value: state.txtForwarding2S2, s2Key: 'txtForwarding2S2', toggleEvent: ToggleFW2(), sealEvent: (n, id) => SealEmp2Selected(n, id), breakEvent: (n, id) => SealEmp2Selected(n, id, isBreak: true), width: width),
        const SizedBox(height: 10),
        _fwCard(context, bloc, state, fp, fwNum: 3, visible: state.visibleFW3, dropValue: state.dropdownValueFW3, dropKey: 'dropdownValueFW3', dateStr: state.dtpFW3date, checkValue: state.checkBoxValueFW3, checkKey: 'checkBoxValueFW3', dateKey: 'dtpFW3date', smkValue: state.txtSmk3, smkKey: 'txtSmk3', enRef: state.txtENRef3, enKey: 'txtENRef3', exRef: state.txtExRef3, exKey: 'txtExRef3', sealEmpValue: state.txtSealByEmp3, breakEmpValue: state.txtBreakByEmp3, s1Value: state.txtForwarding3S1, s1Key: 'txtForwarding3S1', s2Value: state.txtForwarding3S2, s2Key: 'txtForwarding3S2', toggleEvent: ToggleFW3(), sealEvent: (n, id) => SealEmp3Selected(n, id), breakEvent: (n, id) => SealEmp3Selected(n, id, isBreak: true), width: width),
        const SizedBox(height: 10),
      ],
      if (state.visibleZB) ...[
        _zbCard(context, bloc, state, fp, 1), const SizedBox(height: 10), _zbCard(context, bloc, state, fp, 2), const SizedBox(height: 10),
      ],
      _sectionCard(children: [
        _sectionLabel('Boarding Officer 1'), _gap(),
        _searchField(
          hint: "Boarding Officer 1", uniqueId: 'search_board1', value: state.txtBoardingOfficer1, enabled: fp["txtBoardingOfficer1"] == true,
          onSearch: () async {
            final emps = await sl<SalesOrderAddRepository>().selectEmployee('', 'Operation');
            AppGlobals.EmployeeList = emps;
            if (!context.mounted) return;
            final navResult7 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Employee(Searchby: 1, SearchId: 0))); if (navResult7 != null) { AppGlobals.SelectEmployeeList = navResult7; }
if (navResult7 != null) { AppGlobals.SelectEmployeeList = navResult7; }

            if (AppGlobals.SelectEmployeeList.AccountName.isNotEmpty) {
              bloc.add(BoardingOfficer1Selected(AppGlobals.SelectEmployeeList.AccountName, AppGlobals.SelectEmployeeList.Id));
              AppGlobals.SelectEmployeeList = EmployeeModel.Empty();
            }
          },
          onClear: () => bloc.add(BoardingOfficer1Selected('', 0)),
        ), _gap(),
        _editField(uniqueId: 'txt_amount1', hint: 'Amount 1', value: state.txtAmount1, enabled: !state.disabledAmount1, onChanged: (v) => bloc.add(UpdateTextField('txtAmount1', v))), _gap(),
        _editField(uniqueId: 'txt_portchargeref1', hint: 'Port Charges Ref', value: state.txtPortChargeRef1, enabled: fp["txtPortChargeRef1"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtPortChargeRef1', v))), _gap(),
        _divider(), _gap(),
        _sectionLabel('Boarding Officer 2'), _gap(),
        _searchField(
          hint: "Boarding Officer 2", uniqueId: 'search_board2', value: state.txtBoardingOfficer2, enabled: fp["txtBoardingOfficer2"] == true,
          onSearch: () async {
            final emps = await sl<SalesOrderAddRepository>().selectEmployee('', 'Operation');
            AppGlobals.EmployeeList = emps;
            if (!context.mounted) return;
            final navResult8 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Employee(Searchby: 1, SearchId: 0))); if (navResult8 != null) { AppGlobals.SelectEmployeeList = navResult8; }
if (navResult8 != null) { AppGlobals.SelectEmployeeList = navResult8; }

            if (AppGlobals.SelectEmployeeList.AccountName.isNotEmpty) {
              bloc.add(BoardingOfficer2Selected(AppGlobals.SelectEmployeeList.AccountName, AppGlobals.SelectEmployeeList.Id));
              AppGlobals.SelectEmployeeList = EmployeeModel.Empty();
            }
          },
          onClear: () => bloc.add(BoardingOfficer2Selected('', 0)),
        ), _gap(),
        _editField(uniqueId: 'txt_amount2', hint: 'Amount 2', value: state.txtAmount2, enabled: !state.disabledAmount2, onChanged: (v) => bloc.add(UpdateTextField('txtAmount2', v))), _gap(),
        _editField(uniqueId: 'txt_portcharges', hint: 'Port Charges', value: state.txtPortCharges, enabled: fp["txtPortCharges"] == true, onChanged: (v) => bloc.add(UpdateTextField('txtPortCharges', v))),
      ]),
    ]);
  }


  Widget _fwCard(
      BuildContext context, SalesOrderAddBloc bloc, SalesOrderAddLoaded state, Map<String, bool> fp, {
        required int fwNum, required bool visible, required String? dropValue, required String dropKey,
        required String dateStr, required bool checkValue, required String checkKey, required String dateKey,
        required String smkValue, required String smkKey, required String enRef, required String enKey,
        required String exRef, required String exKey, required String sealEmpValue, required String breakEmpValue,
        required String s1Value, required String s1Key, required String s2Value, required String s2Key,
        required SalesOrderAddEvent toggleEvent, required SalesOrderAddEvent Function(String, int) sealEvent,
        required SalesOrderAddEvent Function(String, int) breakEvent, required double width,
      }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: colour.border),
        boxShadow: const [BoxShadow(color: Color(0x0A1555F3), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(children: [
        InkWell(
          onTap: () => bloc.add(toggleEvent), borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: visible ? colour.brandLight : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
            child: Row(children: [
              AnimatedRotation(turns: visible ? 0.25 : 0, duration: const Duration(milliseconds: 200), child: const Icon(Icons.arrow_right_rounded, color: colour.brand, size: 28)),
              const SizedBox(width: 8), Text("FW $fwNum", style: AppTypography.heading2(color: colour.brandDark)),
              const SizedBox(width: 12), Expanded(child: _styledDropdown<String>(value: dropValue, items: SalesOrderAddBloc.forwardingNo, enabled: fp[dropKey] == true, onChanged: (v) => bloc.add(UpdateDropdown(dropKey, v)))),
            ]),
          ),
        ),
        if (visible)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              _dateCheckRow(context: context, label: "Date", dateStr: dateStr, checkValue: checkValue, checkKey: checkKey, dateKey: dateKey, enabled: fp[checkKey] == true, bloc: bloc), _gap(),
              _editField(uniqueId: 'txt_smk_$fwNum', hint: 'SMK NO $fwNum', value: smkValue, enabled: fp[smkKey] == true, onChanged: (v) => bloc.add(UpdateTextField(smkKey, v))), _gap(),
              Row(children: [
                Expanded(child: _editField(uniqueId: 'txt_enref_$fwNum', hint: 'R.No $fwNum', value: enRef, enabled: fp[enKey] == true, onChanged: (v) => bloc.add(UpdateTextField(enKey, v)))), const SizedBox(width: 10),
                Expanded(child: _editField(uniqueId: 'txt_exref_$fwNum', hint: 'EX.Ref $fwNum', value: exRef, enabled: fp[exKey] == true, onChanged: (v) => bloc.add(UpdateTextField(exKey, v)))),
              ]), _gap(),
              if (_jobTypeBoxShown('SEAL BY', sealEmpValue)) ...[
              _searchField(
                hint: "Seal By", uniqueId: 'search_seal_$fwNum', value: sealEmpValue, enabled: fp["txtSealByEmp$fwNum"] == true,
                onSearch: () async {
                  final emps = await sl<SalesOrderAddRepository>().selectEmployee('', 'Operation');
                  AppGlobals.EmployeeList = emps;
                  if (!context.mounted) return;
                  final navResult9 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Employee(Searchby: 1, SearchId: 0))); if (navResult9 != null) { AppGlobals.SelectEmployeeList = navResult9; }
if (navResult9 != null) { AppGlobals.SelectEmployeeList = navResult9; }

                  if (AppGlobals.SelectEmployeeList.AccountName.isNotEmpty) { bloc.add(sealEvent(AppGlobals.SelectEmployeeList.AccountName, AppGlobals.SelectEmployeeList.Id)); AppGlobals.SelectEmployeeList = EmployeeModel.Empty(); }
                },
                onClear: () => bloc.add(sealEvent('', 0)),
              ), _gap(),
              ],
              if (_jobTypeBoxShown('BREAK SEAL BY', breakEmpValue)) ...[
              _searchField(
                hint: "B.Seal By", uniqueId: 'search_bseal_$fwNum', value: breakEmpValue, enabled: fp["txtBreakByEmp$fwNum"] == true,
                onSearch: () async {
                  final emps = await sl<SalesOrderAddRepository>().selectEmployee('', 'Operation');
                  AppGlobals.EmployeeList = emps;
                  if (!context.mounted) return;
                  final navResult10 = await Navigator.push(context, MaterialPageRoute(builder: (_) => const Employee(Searchby: 1, SearchId: 0))); if (navResult10 != null) { AppGlobals.SelectEmployeeList = navResult10; }
if (navResult10 != null) { AppGlobals.SelectEmployeeList = navResult10; }

                  if (AppGlobals.SelectEmployeeList.AccountName.isNotEmpty) { bloc.add(breakEvent(AppGlobals.SelectEmployeeList.AccountName, AppGlobals.SelectEmployeeList.Id)); AppGlobals.SelectEmployeeList = EmployeeModel.Empty(); }
                },
                onClear: () => bloc.add(breakEvent('', 0)),
              ), _gap(),
              ],
              Row(children: [
                Expanded(child: _editField(uniqueId: 'txt_s1_$fwNum', hint: 'S1', value: s1Value, enabled: fp[s1Key] == true, onChanged: (v) => bloc.add(UpdateTextField(s1Key, v)))), const SizedBox(width: 10),
                Expanded(child: _editField(uniqueId: 'txt_s2_$fwNum', hint: 'S2', value: s2Value, enabled: fp[s2Key] == true, onChanged: (v) => bloc.add(UpdateTextField(s2Key, v)))),
              ]),
            ]),
          ),
      ]),
    );
  }

  Widget _zbCard(BuildContext context, SalesOrderAddBloc bloc, SalesOrderAddLoaded state, Map<String, bool> fp, int zbNum) {
    final dropKey = zbNum == 1 ? 'dropdownValueZB1' : 'dropdownValueZB2';
    final refKey = zbNum == 1 ? 'txtZBRef1' : 'txtZBRef2';
    final dropVal = zbNum == 1 ? state.dropdownValueZB1 : state.dropdownValueZB2;
    final refVal = zbNum == 1 ? state.txtZBRef1 : state.txtZBRef2;
    return _sectionCard(children: [
      Row(children: [
        Text("ZB $zbNum", style: AppTypography.heading2(color: colour.brandDark)),
        const SizedBox(width: 12),
        Expanded(child: _styledDropdown<String>(value: dropVal, items: SalesOrderAddBloc.zbNo, enabled: fp[dropKey] == true, onChanged: (v) => bloc.add(UpdateDropdown(dropKey, v)))),
      ]), _gap(),
      _editField(uniqueId: 'txt_zbref_$zbNum', hint: 'ZB Ref $zbNum', value: refVal, enabled: fp[refKey] == true, onChanged: (v) => bloc.add(UpdateTextField(refKey, v))),
    ]);
  }

  Widget _addressCard({
    required String title,
    required String addressValue,
    required String qtyValue,
    required String weightValue,
    required bool addressEnabled,
    required bool qtyEnabled,
    required bool weightEnabled,
    required String addressUniqueId,
    required String qtyUniqueId,
    required String weightUniqueId,
    required ValueChanged<String> onAddressChanged,
    required ValueChanged<String> onQtyChanged,
    required ValueChanged<String> onWeightChanged,
    required VoidCallback onSearch,
    required VoidCallback onClear,
    required VoidCallback onList,
    required VoidCallback onAdd,
  }) {
    final isDelivery = title.toLowerCase().contains('delivery');
    final headerIcon = isDelivery ? Icons.local_shipping_rounded : Icons.store_mall_directory_rounded;
    final iconBgColor = colour.brandLight;
    final iconColor = colour.brand;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colour.border),
        boxShadow: const [BoxShadow(color: Color(0x0A1555F3), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: iconBgColor, shape: BoxShape.circle),
                child: Icon(headerIcon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Text(title.replaceAll(' Address', ' Details'), style: AppTypography.heading2(color: colour.textMain).copyWith(fontWeight: FontWeight.w700, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 20),

          // ADDRESS FIELD
          _sectionLabel(title), _gap(),
          _addressMultiField(hint: title, uniqueId: addressUniqueId, value: addressValue, enabled: addressEnabled, onChanged: onAddressChanged, onSearch: onSearch, onClear: onClear),
          const SizedBox(height: 16),

          // QTY & WT
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('Qty'), _gap(),
                    _editField(uniqueId: qtyUniqueId, hint: 'Qty', value: qtyValue, enabled: qtyEnabled, onChanged: onQtyChanged),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('Wt'), _gap(),
                    _editField(uniqueId: weightUniqueId, hint: 'Wt', value: weightValue, enabled: weightEnabled, keyboardType: TextInputType.number, onChanged: onWeightChanged),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ACTION BUTTONS
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: onList,
                icon: const Icon(Icons.format_list_bulleted_rounded, size: 20, color: colour.brand),
                label: Text('View List', style: AppTypography.bodyLarge(color: colour.brand).copyWith(fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: colour.brand),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
                label: Text('Add New', style: AppTypography.bodyLarge(color: Colors.white).copyWith(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colour.brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // every box is built (not lazily) so the review's Fix can scroll to one below the screen
  Widget _tabScroll({required List<Widget> children}) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
  Widget _sectionCard({required List<Widget> children}) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: colour.border), boxShadow: const [BoxShadow(color: Color(0x0A1555F3), blurRadius: 8, offset: Offset(0, 2))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children));
  Widget _sectionLabel(String t) => Text(t, style: AppTypography.bodySmall(color: colour.textSub));
  Widget _labelText(String t) => Text(t, style: AppTypography.bodyLarge(color: colour.textMain));
  Widget _gap() => const SizedBox(height: 10);

  /// Vessel Status for one side: one tap, three choices; tapping the picked one again clears it
  /// (change sale-order-vessel-status).
  List<Widget> _vesselStatus(SalesOrderAddBloc bloc, {required bool off, required String value, required bool enabled}) {
    return [
      _twoWaySwitch(
        label: 'Vessel Status', keyPrefix: off ? 'o_vessel_status' : 'l_vessel_status', choices: kVesselStatuses, value: value, enabled: enabled,
        onPick: (v) => bloc.add(VesselStatusSelected(off: off, value: v)),
      ),
      _gap(),
    ];
  }

  /// Berth or Boat for one side, and - only for BOAT - whose boat (change sale-order-web-parity).
  /// Two taps at most: a two-way switch each, no search page for two choices. Tapping the picked
  /// choice again clears it.
  List<Widget> _berthOrBoat(SalesOrderAddBloc bloc,
      {required bool off, required String choice, required String boatName, required bool enabled}) {
    return [
      _twoWaySwitch(
        label: 'Berth or Boat', keyPrefix: off ? 'o_berth_or_boat' : 'l_berth_or_boat', choices: kBerthOrBoat, value: choice, enabled: enabled,
        onPick: (v) => bloc.add(BerthOrBoatSelected(off: off, value: v)),
      ),
      _gap(),
      if (choice == kBoat) ...[
        _twoWaySwitch(
          label: 'Boat Name', keyPrefix: off ? 'o_boat_name' : 'l_boat_name', choices: kBoatNames, value: boatName, enabled: enabled,
          onPick: (v) => bloc.add(BoatNameSelected(off: off, value: v)),
        ),
        _gap(),
      ],
    ];
  }

  Widget _twoWaySwitch({
    required String label, required String keyPrefix, required List<String> choices,
    required String value, required bool enabled, required ValueChanged<String> onPick,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel(label),
      const SizedBox(height: 6),
      Row(children: [
        for (var i = 0; i < choices.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true, selected: value == choices[i], label: '$label ${choices[i]}',
              child: InkWell(
                key: ValueKey('${keyPrefix}_${choices[i]}'),
                borderRadius: BorderRadius.circular(10),
                onTap: enabled ? () => onPick(value == choices[i] ? '' : choices[i]) : null,
                child: Container(
                  height: 44, alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == choices[i] ? colour.brand : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: value == choices[i] ? colour.brand : colour.border),
                  ),
                  child: Text(choices[i],
                      style: AppTypography.bodySmall(color: value == choices[i] ? Colors.white : (enabled ? colour.textMain : colour.textSub))
                          .copyWith(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
        ],
      ]),
    ]);
  }

  /// Whether the job type ticks this box on the web's JobType Fields page ("SEAL BY", "BREAK SEAL BY").
  /// A box that already holds a value is always shown, so data is never out of sight.
  bool _jobTypeBoxShown(String name, String value) =>
      value.trim().isNotEmpty || AppGlobals.JobTypeDetailsList.any((d) => d.Description.trim().toUpperCase() == name);
  Widget _divider() => const Divider(color: colour.border, thickness: 1);
  Widget _dateTapBox({required String date, required VoidCallback? onTap}) => GestureDetector(onTap: onTap, child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: colour.brandLight, borderRadius: BorderRadius.circular(10), border: Border.all(color: colour.border)), child: Row(children: [const Icon(Icons.calendar_today_rounded, color: colour.brand, size: 15), const SizedBox(width: 8), Flexible(child: Text(date, style: AppTypography.bodyLarge(color: colour.brandDark)))])));

  Widget _searchField({required String hint, required String uniqueId, required String value, required bool enabled, required VoidCallback onSearch, required VoidCallback onClear}) {
    final action = enabled ? (value.isEmpty ? onSearch : onClear) : null;
    return _anchor(uniqueId, GestureDetector(
      key: ValueKey(uniqueId),
      onTap: action,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50), decoration: BoxDecoration(color: enabled ? Colors.white : colour.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: enabled ? colour.border : colour.border.withValues(alpha: 0.3))),
        child: Row(children: [
          const SizedBox(width: 12),
          // a filled box keeps its name above the value, so the user can tell which box it is (owner 2026-12-05)
          Expanded(
            child: value.isEmpty
                ? Text(hint, style: AppTypography.bodyLarge(color: colour.textSub.withValues(alpha: 0.45)), overflow: TextOverflow.ellipsis)
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(hint, style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(value, style: AppTypography.bodyLarge(color: colour.textMain), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
          ),
          Padding(padding: const EdgeInsets.all(10), child: Icon(value.isEmpty ? Icons.search_rounded : Icons.close_rounded, color: enabled ? colour.brand : colour.textSub.withValues(alpha: 0.25), size: 20)),
        ]),
      ),
    ));
  }

  Widget _editField({required String hint, required String uniqueId, required String value, required bool enabled, required ValueChanged<String> onChanged, int minLines = 1, int? maxLines = 1, TextInputType keyboardType = TextInputType.text}) {
    return _anchor(uniqueId, TextField(
      controller: _getController(uniqueId, value),
      enabled: enabled,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: keyboardType,
      textCapitalization: TextCapitalization.characters,
      style: AppTypography.bodyLarge(color: colour.textMain),
      decoration: _inputDecoration(hint, enabled),
    ));
  }

  InputDecoration _inputDecoration(String hint, bool enabled) => InputDecoration(
        // the name floats above the text once typed (owner 2026-12-05: filled boxes lost their name)
        labelText: hint, labelStyle: AppTypography.bodyLarge(color: colour.textSub.withValues(alpha: 0.6)),
        floatingLabelStyle: AppTypography.bodySmall(color: colour.brand),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        filled: true, fillColor: enabled ? Colors.white : colour.surface,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: colour.border)),
        disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: colour.border.withValues(alpha: 0.3))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: colour.brand, width: 1.5)),
      );

  Widget _addressMultiField({required String hint, required String uniqueId, required String value, required bool enabled, required ValueChanged<String> onChanged, VoidCallback? onSearch, VoidCallback? onClear}) {
    return _anchor(uniqueId, Container(
      constraints: const BoxConstraints(minHeight: 110), decoration: BoxDecoration(color: enabled ? Colors.white : colour.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: colour.border)),
      child: TextField(
        controller: _getController(uniqueId, value),
        enabled: enabled, onChanged: onChanged, maxLines: null, minLines: 4, textCapitalization: TextCapitalization.characters,
        style: AppTypography.bodyLarge(color: colour.textMain).copyWith(height: 1.4),
        decoration: InputDecoration(
          labelText: hint, labelStyle: AppTypography.bodyLarge(color: colour.textSub.withValues(alpha: 0.6)), floatingLabelStyle: AppTypography.bodySmall(color: colour.brand), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14), border: InputBorder.none,
          suffixIcon: onSearch != null ? GestureDetector(onTap: value.isEmpty ? onSearch : onClear, child: Padding(padding: const EdgeInsets.all(8), child: Icon(value.isEmpty ? Icons.search_rounded : Icons.close_rounded, color: colour.brand, size: 24))) : null,
        ),
      ),
    ));
  }

  Widget _styledDropdown<T>({required T? value, required List<T> items, required bool enabled, required ValueChanged<T?> onChanged}) => Container(
    key: ValueKey('dropdown_${T}_$value'), padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: enabled ? Colors.white : colour.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: enabled ? colour.border : colour.border.withValues(alpha: 0.3))),
    child: DropdownButtonHideUnderline(child: DropdownButton<T>(isExpanded: true, value: value, onChanged: enabled ? onChanged : null, style: AppTypography.bodyLarge(color: colour.textMain), icon: const Icon(Icons.keyboard_arrow_down_rounded, color: colour.brand, size: 20), items: items.map((v) => DropdownMenuItem<T>(value: v, child: Text(v.toString(), style: AppTypography.bodyLarge(color: colour.textMain)))).toList())),
  );


  Widget _dateCheckRow({required BuildContext context, required String label, required String dateStr, required bool checkValue, required String checkKey, required String dateKey, required bool enabled, required SalesOrderAddBloc bloc, bool showTime = false}) {
    // 1. ADDED ':ss' TO FORMAT SO SECONDS ARE VISIBLE IN UI
    final fmt = showTime ? "dd-MM-yyyy HH:mm:ss" : "dd-MM-yyyy";
    return _anchor(dateKey, Row(children: [
      SizedBox(width: 90, child: Text(label, style: AppTypography.bodySmall(color: colour.textMain))),
      Expanded(
        child: GestureDetector(
          onTap: () async {
            if (!checkValue || !enabled) return;
            final date = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100), builder: (ctx, child) => Theme(data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: colour.brand, onPrimary: Colors.white, onSurface: colour.textMain)), child: child!));
            if (date != null) {
              if (showTime) {
                  if (!context.mounted) return;
                  final time = await showTimePicker(context: context, initialTime: TimeOfDay.now(), builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!));
                  if (time != null && context.mounted) {
                    int tempSec = 0;
                    final sec = await showDialog<int>(
                      context: context,
                      builder: (BuildContext ctx) {
                        return AlertDialog(
                          title: Text('Select Seconds', style: AppTypography.heading2(color: colour.brandDark)),
                          content: SizedBox(
                            height: 150,
                            child: CupertinoPicker(
                              scrollController: FixedExtentScrollController(initialItem: 0),
                              itemExtent: 32.0,
                              onSelectedItemChanged: (int index) => tempSec = index,
                              children: List<Widget>.generate(60, (int index) => Center(child: Text(index.toString().padLeft(2, '0')))),
                            ),
                          ),
                          actions: [
                            TextButton(child: const Text('OK'), onPressed: () => Navigator.of(ctx).pop(tempSec)),
                          ],
                        );
                      },
                    );
                    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute, sec ?? 0);
                    bloc.add(UpdateDate(dateKey, DateFormat("yyyy-MM-dd HH:mm:ss").format(combined)));
                  }
                } else {
                bloc.add(UpdateDate(dateKey, DateFormat("yyyy-MM-dd").format(date)));
              }
            }
          },
          child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: checkValue ? colour.brandLight : colour.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: checkValue ? colour.border : colour.border.withValues(alpha: 0.3))), child: Row(children: [const Icon(Icons.calendar_today_rounded, size: 14, color: colour.brand), const SizedBox(width: 8), Expanded(child: Text(DateFormat(fmt).format(DateTime.parse(dateStr)), style: AppTypography.bodySmall(color: checkValue ? colour.brandDark : colour.textSub)))])),
        ),
      ),
      const SizedBox(width: 8),
      Transform.scale(scale: 1.1, child: Checkbox(value: checkValue, activeColor: colour.brand, side: const BorderSide(color: colour.border, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)), onChanged: enabled ? (v) => bloc.add(UpdateCheckbox(checkKey, v!)) : null)),
    ]));
  }



  /// Products from the shared Java item master, as a search sheet (the code is searched too).
  Future<ItemDraft?> _pickProduct(BuildContext context, {ItemDraft? keep}) async {
    final picked = await showPickSheet<ProductModel>(
      context,
      title: keep == null ? 'Add item' : 'Change item',
      searchHint: 'Search product name or code',
      autofocus: true,
      icon: Icons.inventory_2_outlined,
      options: () => [
        for (final p in AppGlobals.ProductList)
          PickOption(p, p.ProductName,
              keywords: p.Productcode,
              note: [if (p.Productcode.trim().isNotEmpty) p.Productcode.trim(), if (p.SaleRate > 0) p.SaleRate.toStringAsFixed(2)]
                  .join(' · ')),
      ],
      refresh: () => sl<LegacyApiRepository>().SelectProductList(context),
      selected: (p) => p.Id == keep?.productId,
    );
    if (picked == null) return null;
    // the product's sale rate is filled in, as on the web; the quantity and GST typed so far are kept
    return ItemDraft(
      productId: picked.Id,
      code: picked.Productcode,
      name: picked.ProductName,
      qty: keep?.qty ?? 1,
      rate: picked.SaleRate > 0 ? picked.SaleRate : (keep?.rate ?? 0),
      gst: keep?.gst ?? picked.GST,
    );
  }

  /// The customer's quoted / usual rates of one product (the web's rate suggestions); null without a customer.
  Future<List<ItemRates>> Function()? _ratesFor(SalesOrderAddLoaded s, int productId) {
    if (s.custId <= 0 || productId <= 0 || !sl.isRegistered<ChargesHintApi>()) return null;
    final request = ChargeRatesRequest(
      customerId: s.custId,
      jobTypeId: s.jobTypeId,
      port: s.txtLPort.trim().isNotEmpty ? s.txtLPort.trim() : s.txtOPort.trim(),
      origin: s.txtOrigin.trim(),
      destination: s.txtDestination.trim(),
      weight: s.txtWeight.trim(),
      symbolId: JsonRead.integer(s.loadedMaster['symbolId']),
      itemIds: [productId],
      quantity: s.txtQuantity.trim(),
    );
    return () => sl<ChargesHintApi>().rates(request);
  }

  /// Add an item ([index] null: product search first) or change line [index]; "Add & next" keeps going.
  Future<void> _itemFlow(BuildContext context, {int? index}) async {
    final bloc = context.read<SalesOrderAddBloc>();
    ItemDraft? draft;
    if (index == null) {
      draft = await _pickProduct(context);
    } else {
      final s = bloc.state;
      if (s is! SalesOrderAddLoaded || index >= s.productViewList.length) return;
      final p = s.productViewList[index];
      draft = ItemDraft(
        productId: index < s.productIds.length ? s.productIds[index] : p.ItemMasterRefId,
        code: p.ProductCode,
        name: p.ProductName,
        qty: p.ItemQty,
        rate: p.SalesRate,
        gst: p.TaxPercent,
      );
    }
    while (draft != null) {
      if (!context.mounted) return;
      final s = bloc.state;
      if (s is! SalesOrderAddLoaded) return;
      final choice = await showItemSheet(context, draft,
          isNew: index == null,
          loadRates: _ratesFor(s, draft.productId),
          // the rate log (as the web): what was shown and which chip was tapped, sent after the save
          onRatesShown: (r) => bloc.add(RatesShown(r)),
          onRateChosen: (id, choice) => bloc.add(RateChosen(id, choice)));
      if (!context.mounted) return;
      switch (choice) {
        case null:
          return;
        case ItemChangeProduct(draft: final d):
          draft = await _pickProduct(context, keep: d) ?? d;
        case ItemSave(draft: final d, :final next):
          bloc.add(SaveProductLine(
              index: index, productId: d.productId, code: d.code, name: d.name, qty: d.qty, rate: d.rate, gst: d.gst));
          if (!next) return;
          index = null;
          draft = await _pickProduct(context);
        case ItemRemove():
          if (index != null) _removeItem(context, s, index);
          return;
      }
    }
  }

  /// Removes line [i] at once, with Undo on the snack bar.
  void _removeItem(BuildContext context, SalesOrderAddLoaded s, int i) {
    if (i >= s.productViewList.length) return;
    final bloc = context.read<SalesOrderAddBloc>();
    final line = s.productViewList[i];
    final id = i < s.productIds.length ? s.productIds[i] : line.ItemMasterRefId;
    bloc.add(RemoveProduct(i));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${line.ProductName} removed'),
        action: SnackBarAction(label: 'Undo', onPressed: () => bloc.add(RestoreProduct(i, line, id))),
      ));
  }

  /// One item line: name, qty x rate (+ GST), amount; tap to change, bin to remove.
  Widget _itemCard(BuildContext context, SalesOrderAddLoaded s, int i) {
    final p = s.productViewList[i];
    final noPrice = !(p.SalesRate > 0) || !(p.ItemQty > 0);
    String n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    final canEdit = s.fieldPermission["addProduct"] == true;
    return Padding(
      key: ValueKey('item-card-$i'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: canEdit ? () => _itemFlow(context, index: i) : null,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: noPrice ? Colors.orange.shade300 : colour.border),
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: colour.brandLight,
                child: Text('${i + 1}', style: AppTypography.bodySmall(color: colour.brand).copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.ProductName, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge(color: colour.textMain, fontWeight: FontWeight.w600)),
                  Text('${n(p.ItemQty)} × ${p.SalesRate.toStringAsFixed(2)}${p.TaxPercent != 0 ? ' + GST ${n(p.TaxPercent)}%' : ''}',
                      style: AppTypography.bodySmall(color: colour.textSub)),
                  if (noPrice)
                    Text('No price yet', style: AppTypography.bodySmall(color: Colors.orange.shade800)),
                ]),
              ),
              Text(p.Amount.toStringAsFixed(2),
                  style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
              IconButton(
                key: Key('item-delete-$i'),
                tooltip: 'Remove',
                onPressed: canEdit ? () => _removeItem(context, s, i) : null,
                icon: const Icon(Icons.delete_outline_rounded, color: colour.red, size: 22),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _showPickUpList(BuildContext context, SalesOrderAddLoaded state) {
    final bloc = context.read<SalesOrderAddBloc>();
    showDialog(barrierDismissible: false, context: context, builder: (ctx) => BlocProvider.value(value: bloc, child: const _AddressListDialog(title: "PickUp Address & Qty List", isPickUp: true)));
  }
  void _showDeliveryList(BuildContext context, SalesOrderAddLoaded state) {
    final bloc = context.read<SalesOrderAddBloc>();
    showDialog(barrierDismissible: false, context: context, builder: (ctx) => BlocProvider.value(value: bloc, child: const _AddressListDialog(title: "Delivery Address & Qty List", isPickUp: false)));
  }

}

class _AddressListDialog extends StatelessWidget {
  final String title;
  final bool isPickUp;
  const _AddressListDialog({required this.title, required this.isPickUp});

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final double height = MediaQuery.of(context).size.height;
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: width * 0.95, // Konjam width adhigam aakkirukken Wt ulla vara
        height: height * 0.65,
        padding: const EdgeInsets.all(16),
        child: BlocBuilder<SalesOrderAddBloc, SalesOrderAddState>(builder: (context, state) {
          if (state is! SalesOrderAddLoaded) return const SizedBox();
          final bloc = context.read<SalesOrderAddBloc>();

          final addresses = isPickUp ? state.pickUpAddressList : state.deliveryAddressList;
          final quantities = isPickUp ? state.pickUpQuantityList : state.deliveryQuantityList;
          // ==========================================
          // PUDHUSA WEIGHT LIST-A EDUKkurom
          // ==========================================
          final weights = isPickUp ? state.pickUpWeightList : state.deliveryWeightList;

          return Column(children: [
            Row(children: [
              Container(width: 36, height: 36, decoration: BoxDecoration(color: colour.brandLight, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.list_rounded, color: colour.brand, size: 20)),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppTypography.heading2(color: colour.textMain), overflow: TextOverflow.ellipsis)),
              GestureDetector(onTap: () => Navigator.of(context, rootNavigator: true).pop(), child: Container(width: 32, height: 32, decoration: BoxDecoration(color: colour.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: colour.border)), child: const Icon(Icons.close_rounded, color: colour.textSub, size: 18))),
            ]),
            const SizedBox(height: 10),
            const Divider(color: colour.border),
            const SizedBox(height: 6),

            // --- PUDHU HEADER ROW (Theliva irukka) ---
            Row(
              children: [
                Expanded(flex: 3, child: Text('Address', style: AppTypography.bodySmall(color: colour.textSub))),
                const SizedBox(width: 8),
                Expanded(flex: 1, child: Text('Qty', textAlign: TextAlign.center, style: AppTypography.bodySmall(color: colour.textSub))),
                const SizedBox(width: 8),
                Expanded(flex: 1, child: Text('Wt', textAlign: TextAlign.center, style: AppTypography.bodySmall(color: colour.textSub))),
                const SizedBox(width: 26), // Spacer for delete icon
              ],
            ),
            const SizedBox(height: 6),

            Expanded(
                child: addresses.isEmpty
                    ? Center(child: Text('No records', style: AppTypography.bodyLarge(color: colour.textSub)))
                    : ListView.builder(
                    itemCount: addresses.length,
                    itemBuilder: (ctx, index) {
                      return InkWell(
                        onLongPress: () async {
                          final del = await ConfirmationMsgYesNo(context, "Are you sure to delete?");
            if (!context.mounted) return;
                          if (del == true) { if (isPickUp) { bloc.add(RemovePickUpAddress(index)); } else { bloc.add(RemoveDeliveryAddress(index)); } }
                        },
                        onTap: () {
                          if (isPickUp) { bloc.add(SelectPickUpFromList(index)); } else { bloc.add(SelectDeliveryFromList(index)); }
                          Navigator.of(context, rootNavigator: true).pop();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: colour.border), boxShadow: const [BoxShadow(color: Color(0x0A1555F3), blurRadius: 6, offset: Offset(0, 2))]),
                          child: Row(children: [
                            // 1. Address
                            Expanded(flex: 3, child: Text(addresses[index].toString(), style: AppTypography.bodySmall(color: colour.textMain))),
                            const SizedBox(width: 8),

                            // 2. Quantity
                            Expanded(flex: 1, child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4), decoration: BoxDecoration(color: colour.brandLight, borderRadius: BorderRadius.circular(8)), child: Text(index < quantities.length ? quantities[index].toString() : '', textAlign: TextAlign.center, style: AppTypography.bodySmall(color: colour.brand)))),
                            const SizedBox(width: 8),

                            // 3. Weight (PUDHUSA ADD PANNADHU)
                            Expanded(flex: 1, child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4), decoration: BoxDecoration(color: colour.brandLight, borderRadius: BorderRadius.circular(8)), child: Text(index < weights.length ? weights[index].toString() : '', textAlign: TextAlign.center, style: AppTypography.bodySmall(color: colour.brand)))),
                            const SizedBox(width: 8),

                            // 4. Delete Icon
                            GestureDetector(onTap: () async { final del = await ConfirmationMsgYesNo(context, "Are you sure to delete?");
            if (!context.mounted) return; if (del == true) { if (isPickUp) { bloc.add(RemovePickUpAddress(index)); } else { bloc.add(RemoveDeliveryAddress(index)); } } }, child: const Icon(Icons.delete_rounded, color: colour.red, size: 18)),
                          ]),
                        ),
                      );
                    }
                )
            ),
          ]);
        }),
      ),
    );
  }
}