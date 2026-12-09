import 'package:maleva/features/job_handling/cs_workload_page.dart' show csWorkloadPath;
import 'package:maleva/features/job_handling/job_handling_models.dart' show canOpenCsWorkload;
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart' show canOpenWarehouseStock;
import 'package:maleva/features/warehouse_stock/warehouse_stock_page.dart' show warehouseStockPath;
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/forwarding_requests/view/forwarding_requests_page.dart';
import 'package:maleva/features/purchase_requests/push_route.dart';
import 'package:maleva/features/operations/forwarding/bloc/forwarding_event.dart';
import 'package:maleva/features/transaction/viewsaleorder/view/viewsaleorder_tab.dart';
import '../core/di/injection.dart';
import '../core/theme/tokens.dart';
import '../features/airfreight/updateairfreight/bloc/airfreight_bloc.dart';
import '../features/airfreight/updateairfreight/bloc/airfreight_event.dart';
import '../features/airfreight/updateairfreight/view/airfreight_tab.dart';
import '../features/boarding/updateboardingdetails/bloc/updateboardingdetails_bloc.dart';
import '../features/boarding/updateboardingdetails/bloc/updateboardingdetails_event.dart';
import '../features/boarding/updateboardingdetails/view/updateboardingdetails_tab.dart';
import '../features/dashboard/common_tabs/emailinbox/view/emailinbox_tab.dart';
import '../features/dashboard/common_tabs/enquiry/view/view/enquiry_tab.dart';
import '../features/dashboard/common_tabs/fwbreakseal/view/fwbreakseal_tab.dart';
import '../features/dashboard/common_tabs/googlereview/view/googlereview_tab.dart';
import '../features/dashboard/common_tabs/jobstatusupdate/view/jobstatusupdate_tab.dart';
import '../features/dashboard/common_tabs/spotsaleorder/view/spotsaleorder_view.dart';
import '../features/dashboard/common_tabs/stockinentry/bloc/stock_in_entry_bloc.dart';
import '../features/dashboard/common_tabs/stockinentry/bloc/stock_in_entry_event.dart';
import '../features/dashboard/common_tabs/stockinentry/view/stock_in_entry_ui.dart';
import '../features/dashboard/common_tabs/stocktransfer/bloc/stock_transfer_bloc.dart';
import '../features/dashboard/common_tabs/stocktransfer/view/stock_transfer_page.dart';
import '../features/dashboard/common_tabs/stockupdate/bloc/stock_update_bloc.dart';
import '../features/dashboard/common_tabs/stockupdate/bloc/stock_update_event.dart';
import '../features/dashboard/common_tabs/stockupdate/view/stock_update_tab.dart' show StockUpdate;
import '../features/operations/forwarding/bloc/forwarding_bloc.dart';
import '../features/operations/forwarding/view/forwarding_tab.dart';
import '../features/operations/forwardingsalary/bloc/forwardingsalary_bloc.dart';
import '../features/operations/forwardingsalary/bloc/forwardingsalary_event.dart';
import '../features/operations/forwardingsalary/view/forwardingsalary_tab.dart';
import '../features/operations/forwardingsmk/view/forwardingsmk_tab.dart';
import '../features/transaction/enquirytrmaster/view/view/enquirytrview_tab.dart';
import '../features/planning/plans/view/plans_page.dart';
import '../features/transaction/prealertview/view/prealertview_tab.dart';
import '../features/transaction/salesorder/view/view/salesorderview_tab.dart';
import '../features/dashboard/common_tabs/vesselplanningweb/view/vesselplanningweb_tab.dart';
import 'menu_label.dart';
import '../features/transport/fuelentry/add/bloc/fuelentry_bloc.dart';
import '../features/transport/fuelentry/add/bloc/fuelentry_event.dart';
import '../features/transport/fuelentry/add/view/fuelentry_tab.dart';
import '../features/transport/licenseupdate/bloc/licenseupdate_bloc.dart';
import '../features/transport/licenseupdate/bloc/licenseupdate_event.dart';
import '../features/transport/licenseupdate/view/licenseupdate_tab.dart';
import '../features/transport/maintenance/view/maintenance_tab.dart';
import '../features/rti/list/view/rti_list_page.dart';
import '../features/troubleshoot/view/troubleshoot_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:maleva/core/session/work_jobs.dart';
import '../features/dashboard/forwarding_agent_dashboard/push_route.dart' show rtiActivitiesPath;
import '../features/forwarding_agent/release_nos/release_nos_tab.dart' show releaseNosPath;
import '../features/dashboard/work_tabs/work_tabs.dart' show rtiActivitiesInMenu;
import 'package:maleva/core/models/shared/menu_master_model.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import '../features/ir_report/presentation/ir_report_routes.dart';
import '../features/truck_location/presentation/truck_location_routes.dart';

class Menulist extends StatefulWidget {
  const Menulist({super.key});
  @override
  State<Menulist> createState() => _MenulistState();
}

class _MenulistState extends State<Menulist>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _fade;
  late final Animation<Offset>   _slide;
  final TextEditingController    _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(-0.12, 0), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
    _search.addListener(
            () => setState(() => _query = _search.text.toLowerCase()));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _search.dispose();
    super.dispose();
  }

  List<MenuMasterModel> get _rootItems => AppGlobals.parentclass.where((e) {
    if (e.FormText.trim().isEmpty) return false;

    if (_query.isEmpty) return true;
    return menuLabel(e.FormText).toLowerCase().contains(_query) ||
        AppGlobals.objMenuMaster
            .where((c) => c.ParentId == e.Id)
            .any((c) => menuLabel(c.FormText).toLowerCase().contains(_query));
  }).toList();


  @override
  Widget build(BuildContext context) {
    return Drawer(
      elevation: 0,
      backgroundColor: colour.cWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: SafeArea(
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                _buildSearchBar(),
                Expanded(child: _buildMenuList()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colour.cBlueDark, colour.cBlue, colour.cBlueLight],
            stops: [0.0, 0.55, 1.0],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: colour.cBlue.withValues(alpha: 0.30),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: colour.cBlue.withValues(alpha: 0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              top: -22, right: -22,
              child: Container(
                width: 90, height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              bottom: -18, left: 10,
              child: Container(
                width: 60, height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22), width: 1),
                        image: DecorationImage(
                            image: AppGlobals.logo, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Maleva',
                            style: AppTypography.bodySmall(color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'LOGISTICS SUITE',
                            style: AppTypography.bodySmall(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [

                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.20)),
                      ),
                      child: Text(
                        AppGlobals.appversion,
                        style: AppTypography.bodySmall(color: Colors.white),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          width: 6, height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4ADE80),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Online',
                          style: AppTypography.bodySmall(color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: colour.cSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colour.cBorder, width: 1.5),
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            const Icon(Icons.search_rounded, size: 18, color: colour.cSub),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                style: AppTypography.bodyLarge(color: colour.cText),
                decoration: InputDecoration(
                  hintText: 'Search menu…',
                  hintStyle: AppTypography.bodyLarge(color: colour.cSub),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_query.isNotEmpty)
              GestureDetector(
                onTap: () => _search.clear(),
                child: Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Icon(Icons.close_rounded, size: 16, color: colour.cSub),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuList() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            itemCount: _rootItems.length,
            itemBuilder: (ctx, i) => _MenuTile(
              entry: _rootItems[i],
              drawerContext: context,
              searchQuery: _query,
            ),
          ),
        ),
        if (rtiActivitiesInMenu(WorkJobs.current())) _buildRtiActivitiesTile(),
        if (rtiActivitiesInMenu(WorkJobs.current()))
          _buildRtiActivitiesTile(title: 'Release no', path: releaseNosPath, icon: Icons.confirmation_number_outlined),
        // Purchase requests (owner 2026-11-12): every employee asks before buying. Drivers are not employees.
        if (AppPreferences.getDriverLogin() != 1)
          _buildRtiActivitiesTile(title: 'Purchase Requests', path: purchaseRequestsPath, icon: Icons.shopping_cart_outlined),
        // CS Workload (change js4-cs-workload): Super Admin, Admin and Customer Service, as the web menu
        if (AppPreferences.getDriverLogin() != 1 && canOpenCsWorkload(AppPreferences.getRoleId()))
          _buildRtiActivitiesTile(title: 'CS Workload', path: csWorkloadPath, icon: Icons.groups_2_outlined),
        // Warehouse Stock In (change ws1-warehouse-stock-in): the roles the server allows, never a driver
        if (canOpenWarehouseStock(roleId: AppPreferences.getRoleId(), isDriver: AppPreferences.getDriverLogin() == 1))
          _buildRtiActivitiesTile(title: 'Warehouse Stock In', path: warehouseStockPath, icon: Icons.add_a_photo_outlined),
        _buildTroubleshootTile(),
      ],
    );
  }

  /// RTI Activities for a person with the forwarding agent extra job whose dashboard has no such tab
  /// (owner, 2026-11-02). Opens the same page as the RTI stop notices; the server shows only their own stops.
  Widget _buildRtiActivitiesTile({String title = 'RTI Activities', String path = rtiActivitiesPath, IconData icon = Icons.local_shipping_outlined}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      child: GestureDetector(
        onTap: () {
          final router = GoRouter.of(context);
          Navigator.of(context).pop();
          router.push(path);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCFE0FF)),
          ),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9E7FF),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF1D4ED8)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: AppTypography.bodyLarge(color: const Color(0xFF1E3A8A))),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 12, color: const Color(0xFF1D4ED8).withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTroubleshootTile() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
      child: GestureDetector(
        onTap: () => showTroubleshootSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E8),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFFE9B8)),
          ),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1CE),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.bug_report_outlined,
                    size: 18, color: Color(0xFFB8860B)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Report a Problem',
                  style: AppTypography.bodyLarge(color: const Color(0xFF8A6400)),
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 12, color: const Color(0xFFB8860B).withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }

}




class _MenuTile extends StatefulWidget {
  final MenuMasterModel entry;
  final BuildContext    drawerContext;
  final int            depth;
  final String         searchQuery;

  const _MenuTile({
    required this.entry,
    required this.drawerContext,
    this.depth = 0,
    this.searchQuery = '',
  });

  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  bool _pressed  = false;
  late final AnimationController _expandCtrl;
  late final Animation<double>   _expandAnim;


  List<MenuMasterModel> get _children => AppGlobals.objMenuMaster
      .where((e) => e.ParentId == widget.entry.Id && e.Id != widget.entry.Id && e.FormText.trim().isNotEmpty)
      .toList();

  bool get _hasChildren => _children.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _expandCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 220));
    _expandAnim = CurvedAnimation(
        parent: _expandCtrl, curve: Curves.easeOutCubic);

    if (widget.searchQuery.isNotEmpty && _hasChildren) {
      final hit = _children
          .any((c) => menuLabel(c.FormText).toLowerCase().contains(widget.searchQuery));
      if (hit) {
        _expanded = true;
        _expandCtrl.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _expandCtrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _expandCtrl.forward() : _expandCtrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasChildren) return _buildParent();
    if (widget.entry.FormText == "Logout") return _buildLogout();
    return _buildLeaf();
  }

  Widget _buildLeaf() {
    final meta = _metaFor(widget.entry.FormText);
    return GestureDetector(
      onTapDown:   (_) => setState(() => _pressed = true),
      onTapUp:     (_) => setState(() => _pressed = false),
      onTapCancel: ()  => setState(() => _pressed = false),
      onTap:       ()  => _navigate(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        transform: Matrix4.translationValues(_pressed ? 2 : 0, 0, 0),
        margin: const EdgeInsets.only(bottom: 1),
        padding: EdgeInsets.symmetric(
          horizontal: widget.depth > 0 ? 8 : 10,
          vertical:   widget.depth > 0 ? 8 : 10,
        ),
        decoration: BoxDecoration(
          color: _pressed ? const Color(0xFFF0F4FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            if (widget.depth == 0) ...[
              _buildIconBox(widget.entry.FormText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menuLabel(widget.entry.FormText),
                      style: AppTypography.bodyLarge(color: colour.cText),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        style: AppTypography.bodySmall(color: colour.cSub),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 12, color: colour.cSub.withValues(alpha: 0.6)),
            ] else ...[
              Container(
                width: 5, height: 5,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: colour.cBlue.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Text(
                  menuLabel(widget.entry.FormText),
                  style: AppTypography.bodySmall(color: const Color(0xFF505578)),
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 10, color: colour.cSub.withValues(alpha: 0.4)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildParent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _toggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 1),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: _expanded
                  ? const Color(0xFFF0F4FF)
                  : const Color(0xFFFAFBFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _expanded
                    ? colour.cBlue.withValues(alpha: 0.20)
                    : const Color(0xFFEEF0F8),
              ),
            ),
            child: Row(
              children: [
                _buildIconBox(widget.entry.FormText),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    menuLabel(widget.entry.FormText),
                    style: AppTypography.bodyLarge(color: colour.cBlue),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 20, color: colour.cBlue),
                ),
              ],
            ),
          ),
        ),
        SizeTransition(
          sizeFactor: _expandAnim,
          child: Container(
            margin: const EdgeInsets.only(left: 18, bottom: 4),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                    color: colour.cBlue.withValues(alpha: 0.15), width: 2),
              ),
            ),
            child: Column(
              children: _children
                  .map((c) => _MenuTile(
                entry: c,
                drawerContext: widget.drawerContext,
                depth: widget.depth + 1,
                searchQuery: widget.searchQuery,
              ))
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }


  Widget _buildLogout() {
    return GestureDetector(
      onTap: _navigate,
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 1),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5F6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFE4E7)),
        ),
        child: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.logout_rounded, size: 18, color: colour.cRose),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Logout',
                style: AppTypography.bodyLarge(color: colour.cRose),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: colour.cRose.withValues(alpha: 0.35)),
          ],
        ),
      ),
    );
  }

  Widget _buildIconBox(String name) {
    final accent  = _accentFor(name);
    final bgColor = colour.accentBg[accent]!;
    final fgColor = colour.accentFg[accent]!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(_iconFor(name), size: 18, color: fgColor),
        ),
        Positioned(
          top: 4, right: 4,
          child: Container(
            width: 6, height: 6,
            decoration: BoxDecoration(
              color: fgColor,
              shape: BoxShape.circle,
              border: Border.all(color: colour.cWhite, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  void _navigate() {
    if (widget.entry.FormText == "Logout") {
      AuthHelper.logout(widget.drawerContext);
      return;
    }
    Navigator.pop(widget.drawerContext);
    Future.delayed(const Duration(milliseconds: 80), () {
      if (!mounted) return;
      final ctx = widget.drawerContext;
      if (!ctx.mounted) return;
      switch (widget.entry.FormText) {
        case "Sales Order":
          Navigator.push(ctx, _r(const SaleOrderView()));       break;
        case "Planning":
          Navigator.push(ctx, _r(const PlansPage()));           break;
        case "SpotSaleOrder":
          Navigator.push(ctx, _r(const SpotSaleViewPage()));       break;
        case "PreAlertReport":
          Navigator.push(ctx, _r(const PreAlertReport()));      break;
        case "Email InBox":
          Navigator.push(
            ctx,
            _r(
              Scaffold(
                appBar: AppBar(
                  title: Text(
                    'Email InBox',
                    style: AppTypography.bodyLarge(color: Colors.white),
                  ),
                  backgroundColor: AppTokens.invoiceHeaderStart,
                  iconTheme: const IconThemeData(color: Colors.white),
                ),
                body: const EmailPage(),
              ),
            ),
          );
          break;
        case "Google Review":
          Navigator.push(
            ctx,
            _r(
              Scaffold(
                appBar: AppBar(
                  title: Text(
                    'Google Review',
                    style: AppTypography.bodyLarge(color: Colors.white),
                  ),
                  backgroundColor: AppTokens.invoiceHeaderStart,
                  iconTheme: const IconThemeData(color: Colors.white),
                ),
                body: const ReviewEntryPage(),
              ),
            ),
          );
          break;

        case "Update Air Frieght":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(

                create: (context) => AirFreightBloc()..add(AirFreightStarted(context: context)),
                child: const AirFrieghtUpdate(),
              ),
            ),
          );
          break;

        case "JobStatus Update":
          Navigator.push(ctx, _r(const JobStatusUpdate()));     break;
        // Server menu rows "Forwarding Requests" / "My Forwarding Requests" (forwarding-requests-on-shared-java-api)
        case "Forwarding Requests":
          Navigator.push(ctx, _r(const ForwardingRequestsPage()));     break;
        case "My Forwarding Requests":
          Navigator.push(ctx, _r(const ForwardingRequestsPage(mine: true)));     break;
        case "Forwarding Update":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => sl<FWUpdateBloc>()..add(FWUpdateStarted()),
                child: const FWUpdatePage(),
              ),
            ),
          );
          break;
        case "Forwarding Exit Update":
          Navigator.push(ctx, _r(const FWUpdateBreakSeal()));   break;
        case "View Sale Order":
          Navigator.push(ctx, _r(const GetJobNoPage()));        break;

        case "Forwarding Salary":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => sl<ForwardingSalaryBloc>()..add(ForwardingSalaryStarted()),
                child: const ForwardingSalaryUpdate(),
              ),
            ),
          );
          break;
        case "Update Boarding Details":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => BoardingStatusBloc()..add(BoardingStatusStarted()),
                child: const BoardingStatusUpdate(),
              ),
            ),
          );
          break;

        case "Stock In Entry":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => sl<StockInEntryBloc>()..add(StockInEntryStarted()),
                child: const StockInEntryPage(),
              ),
            ),
          );
          break;


        case "Stock Update":
          Navigator.push(
              ctx,
              MaterialPageRoute(
                builder: (context) => BlocProvider(
                  create: (context) => sl<StockUpdateBloc>()..add( StockUpdateStarted()),
                  child: const StockUpdate(),
                ),
              )
          );
          break;

        case "Stock Transfer":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => sl<StockTransferBloc>()..add(const StockTransferInitialized()),
                child: const StockTransferPage(),
              ),
            ),
          );
          break;
        case "Enquiry Master":
          Navigator.push(
            ctx,
            _r(
              Scaffold(
                appBar: AppBar(
                  title: Text(
                    'Enquiry Screen',
                    style: AppTypography.bodyLarge(color: Colors.white),
                  ),
                  backgroundColor: AppTokens.invoiceHeaderStart,
                  iconTheme: const IconThemeData(color: Colors.white),
                ),
                body: const EnquiryScreen(),
              ),
            ),
          );
          break;
        case "Update RTI Details":
          Navigator.push(ctx, _r(const RtiListPage()));         break;


        case "License Update":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => LicenseUpdateBloc()..add(LicenseUpdateStarted()),
                child: const LicenseUpdate(),
              ),
            ),
          );
          break;


        case "Fuel Entry":
          Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (context) => BlocProvider(
                create: (context) => FuelEntryBloc()..add(FuelEntryStarted()),
                child: const FuelEntry(),
              ),
            ),
          );
          break;

        case "EnquiryTR Master":
          Navigator.push(ctx, _r(const EnquiryTRView()));       break;

        case "Maintenance":
          Navigator.push(ctx, _r(const Maintenance()));         break;
        case "Forwarding SMK Update":
          Navigator.push(ctx, _r(const FWSmkUpdate()));         break;
        case "IR Report":
          Navigator.push(
            ctx,
            IrReportRoutes.list(
              canAdd: widget.entry.PageAdd == 1,
              canEdit: widget.entry.PageEdit == 1,
              canDelete: widget.entry.PageDelete == 1,
            ),
          );
          break;
        case "Truck Location":
          Navigator.push(ctx, TruckLocationRoutes.board());
          break;

        case "Vessel Planning":
          Navigator.push(ctx, _r(VesselPlanningWebTab(
            pageView: widget.entry.PageView == 1,
            pageAdd: widget.entry.PageAdd == 1,
            pageEdit: widget.entry.PageEdit == 1,
            pageDelete: widget.entry.PageDelete == 1,
          ))); 
          break;
        case "Logout":
          AuthHelper.logout(ctx);                                   break;
      }
    });
  }

  PageRouteBuilder _r(Widget page) => PageRouteBuilder(
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, anim, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
    transitionDuration: const Duration(milliseconds: 220),
  );


  IconData _iconFor(String name) {
    switch (name) {
      case "Sales Order":
      case "View Sale Order":
      case "SpotSaleOrder":
      case "View":              return Icons.receipt_long_rounded;
      case "Planning":
      case "Vessel Planning":
      case "VESSEL PLANNING (WEB)":   return Icons.calendar_month_rounded;
      case "Email InBox":       return Icons.mail_outline_rounded;
      case "Google Review":     return Icons.star_outline_rounded;
      case "Update Air Frieght": return Icons.flight_rounded;
      case "JobStatus Update":  return Icons.track_changes_rounded;
      case "Forwarding Requests":
      case "My Forwarding Requests": return Icons.assignment_outlined;
      case "Forwarding Update":
      case "Forwarding Exit Update":
      case "Forwarding SMK Update":
      case "Forwarding Salary": return Icons.local_shipping_outlined;
      case "Stock In Entry":
      case "Stock Update":
      case "Stock Transfer":    return Icons.inventory_2_outlined;
      case "Enquiry Master":
      case "EnquiryTR Master":  return Icons.manage_search_rounded;
      case "Update Boarding Details": return Icons.airline_seat_recline_normal_rounded;
      case "Maintenance":       return Icons.build_outlined;
      case "License Update":    return Icons.badge_outlined;
      case "Update RTI Details": return Icons.description_outlined;
      case "Fuel Entry":        return Icons.local_gas_station_outlined;
      case "PreAlertReport":    return Icons.notifications_outlined;
      case "IR Report":         return Icons.report_problem_outlined;
      case "Truck Location":    return Icons.location_on_outlined;
      case "Logout":            return Icons.logout_rounded;
      default:                  return Icons.folder_outlined;
    }
  }

  colour.Accent _accentFor(String name) {
    switch (name) {
      case "Sales Order":
      case "View Sale Order":
      case "SpotSaleOrder":
      case "View":
      case "Email InBox":
      case "JobStatus Update":
      case "Enquiry Master":
      case "EnquiryTR Master": return colour.Accent.blue;
      case "Planning":
      case "Vessel Planning":
      case "VESSEL PLANNING (WEB)":
      case "PreAlertReport":
      case "Google Review":
      case "Update Boarding Details": return colour.Accent.green;
      case "Update Air Frieght":
      case "Fuel Entry":
      case "Maintenance":
      case "License Update":   return colour.Accent.amber;
      case "Forwarding Requests":
      case "My Forwarding Requests":
      case "Forwarding Update":
      case "Forwarding Exit Update":
      case "Forwarding SMK Update":
      case "Forwarding Salary": return colour.Accent.purple;
      case "Stock In Entry":
      case "Stock Update":
      case "Stock Transfer":   return colour.Accent.teal;
      case "Truck Location":   return colour.Accent.green;
      case "IR Report":
      case "Logout":           return colour.Accent.rose;
      default:                 return colour.Accent.blue;
    }
  }

  String _metaFor(String name) {
    switch (name) {
      case "Sales Order":         return "View & manage orders";
      case "Planning":            return "Schedule & track";
      case "SpotSaleOrder":       return "Quick spot orders";
      case "Vessel Planning":     return "Sea freight planning";
      case "VESSEL PLANNING (WEB)": return "Web style sea freight planning";
      case "Update Air Frieght":  return "Update shipments";
      case "JobStatus Update":    return "Live job tracking";
      case "Email InBox":         return "Messages & alerts";
      case "Google Review":       return "Manage ratings";
      case "Forwarding Requests": return "CS requests to work";
      case "My Forwarding Requests": return "Your requests' progress";
      case "Forwarding Update":   return "Update FW records";
      case "PreAlertReport":      return "Pre-alert status";
      case "Enquiry Master":      return "Customer enquiries";
      case "Update Boarding Details": return "Boarding status";
      case "Fuel Entry":          return "Log fuel usage";
      case "Maintenance":         return "Vehicle upkeep";
      case "License Update":      return "Driver licenses";
      case "IR Report":           return "Incidents and their cost";
      case "Truck Location":      return "Where every truck is, day by day";
      default:                    return '';
    }
  }
}