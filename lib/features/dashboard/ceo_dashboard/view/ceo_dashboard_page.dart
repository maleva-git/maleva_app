import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/theme/tokens.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/notifications/notification_bell.dart';

import 'package:maleva/core/bluetooth/view/Bluetooth_tab.dart';
import 'package:maleva/core/utils/printer_helper.dart';
import 'package:maleva/core/models/shared/barcode_print_model.dart';
import 'package:maleva/core/fuel/fuel_entry_api.dart';
import 'package:maleva/features/dashboard/common_tabs/saleorderview/view/saleorderview_tab.dart';
import 'package:maleva/menu/menulist.dart';

import '../bloc/ceo_dashboard_cubit.dart';
import 'package:maleva/core/session/app_session.dart';

import '../data/ceo_analytics_api.dart';
import '../data/ceo_super_reports_api.dart';
import 'ceo_doc_tab.dart';
import 'ceo_fuel_compare_tab.dart';
import 'ceo_go_to.dart';
import 'ceo_look.dart';
import 'ceo_received_tab.dart';
import 'ceo_report_tabs.dart';
import 'ceo_super_reports_tabs.dart';
import 'ceo_sections.dart';
import 'ceo_widgets.dart';

/// One tab of the CEO screen: CEO reports first, then the Super Admin reports.
/// [color] is the active button's colour of a Super Admin tab (web `TAB_THEMES`); CEO tabs use the dark CEO style.
typedef CeoTab = ({String label, IconData? icon, Widget page, bool ceo, Color? color});

/// The CEO analytics dashboard (`/dashboard/ceo`, role 100 with permission 1; change
/// `ceo-analytics-dashboard`). Tabs as the web CEO page: Sale Orders, Invoices, Expenses, Cash and Money Received
/// (the list behind each number on a tap), then the Super Admin reports Forwarding, Performance, Driver Salary and Fuel,
/// with the side menu. No today pickups or vessel planning (owner 2026-10-19). "All reports" finds any tab by name;
/// a row of quick access buttons (as the web) opens Truck Planning, Truck Location, Vessel Planning, Incident Report
/// and Mail Monitor.
/// The app bar keeps the bell, the ship button and logout; More opens the admin dashboard, Bluetooth and a test
/// print.
class CeoDashboardPage extends StatefulWidget {
  const CeoDashboardPage({
    super.key,
    this.api,
    this.reportsApi,
    this.fuelApi,
    this.companyId,
    this.clock,
    this.onOpenAdmin,
    this.showAdminTabs = true,
  });

  /// For tests; the app takes them from the service locator and the session.
  final CeoAnalyticsApi? api;
  final CeoSuperReportsApi? reportsApi;
  final FuelEntryApi? fuelApi;
  final int? companyId;
  final DateTime Function()? clock;

  /// Opens the admin dashboard; default pushes `/dashboard/admin` so Back returns here.
  final void Function(BuildContext context)? onOpenAdmin;

  /// The side menu and the ship button (tests leave them out).
  final bool showAdminTabs;

  static void _openAdmin(BuildContext context) => GoRouter.of(context).push('/dashboard/admin');

  @override
  State<CeoDashboardPage> createState() => _CeoDashboardPageState();
}

class _CeoDashboardPageState extends State<CeoDashboardPage> with SingleTickerProviderStateMixin {
  late final List<CeoTab> _tabs = _buildTabs();
  late final TabController _controller = TabController(length: _tabs.length, vsync: this);
  late final CeoDashboardCubit _cubit =
      CeoDashboardCubit(widget.api ?? sl<CeoAnalyticsApi>(), clock: widget.clock)..load();

  late final CeoSuperReportsApi _reports = widget.reportsApi ?? sl<CeoSuperReportsApi>();
  late final int _companyId = widget.companyId ?? const PreferencesAppSession().companyId;

  /// The web CEO page's tabs: the CEO reports, then the Super Admin reports it keeps (owner 2026-10-19: no
  /// Overview, no other admin tabs, no today pickups or vessel planning).
  List<CeoTab> _buildTabs() => [
        (label: 'Sale Orders', icon: Icons.receipt_long_rounded, page: const CeoDocTab(source: CeoDocSource.saleOrders), ceo: true, color: null),
        (label: 'Invoices', icon: Icons.request_quote_rounded, page: const CeoDocTab(source: CeoDocSource.invoices), ceo: true, color: null),
        (label: 'Expenses', icon: Icons.shopping_bag_rounded, page: const CeoExpensesTab(), ceo: true, color: null),
        (label: 'Cash', icon: Icons.account_balance_rounded, page: const CeoCashTab(), ceo: true, color: null),
        (label: 'Money Received', icon: Icons.savings_rounded, page: const CeoReceivedTab(), ceo: true, color: null),
        (
          label: 'Forwarding',
          icon: Icons.assignment_turned_in_rounded,
          page: CeoForwardingTab(api: _reports, companyId: _companyId),
          ceo: false,
          color: const Color(0xFFD97706), // web amber-600
        ),
        (
          label: 'Performance',
          icon: Icons.leaderboard_rounded,
          page: CeoPerformanceTab(api: _reports, companyId: _companyId),
          ceo: false,
          color: const Color(0xFF7C3AED), // web violet-600
        ),
        (
          label: 'Driver Salary',
          icon: Icons.badge_rounded,
          page: CeoDriverSalaryTab(api: _reports, companyId: _companyId),
          ceo: false,
          color: const Color(0xFF4F46E5), // web indigo-600 (the RTI tab's colour)
        ),
        // driver app, Petron and GPS side by side per truck (owner 2026-11-19, change ceo-fuel-entry-tab)
        (
          label: 'Fuel',
          icon: Icons.local_gas_station_rounded,
          page: CeoFuelCompareTab(api: () => widget.fuelApi ?? sl<FuelEntryApi>()),
          ceo: false,
          color: const Color(0xFFEA580C), // orange-600
        ),
      ];

  void _openTab(int index) {
    if (index >= 0 && index < _tabs.length) _controller.animateTo(index);
  }

  @override
  void dispose() {
    _controller.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final openAdmin = widget.onOpenAdmin ?? CeoDashboardPage._openAdmin;
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
          backgroundColor: CeoLook.slate50,
          drawer: widget.showAdminTabs ? const Menulist() : null,
          appBar: CustomGradientAppBar(
            title: 'CEO',
            isTablet: isTablet,
            actions: [
              IconButton(
                key: const Key('ceo_all_reports'),
                tooltip: 'All reports',
                icon: Icon(Icons.apps_rounded, size: isTablet ? 28 : 25),
                onPressed: () => _showAllReports(context),
              ),
              NotificationBellButton(isTablet: isTablet),
              if (widget.showAdminTabs)
                IconButton(
                  tooltip: 'Sale order view',
                  icon: Icon(Icons.directions_boat_filled, size: isTablet ? 28 : 25),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Saleorderview())),
                ),
              Builder(
                builder: (context) => PopupMenuButton<String>(
                  key: const Key('ceo_more'),
                  tooltip: 'More',
                  icon: Icon(Icons.more_vert_rounded, size: isTablet ? 28 : 25),
                  onSelected: (v) async {
                    switch (v) {
                      case 'admin':
                        openAdmin(context);
                      case 'bluetooth':
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const BluetoothPage()));
                      case 'print':
                        await printdata([
                          BarcodePrintModel(
                              'MALEVA', 'SHIPNAME', 'SHIPNAME', 'B0005000', '2025-05-04', 'WESTPORT', 'WESTPORT', '(1/3)')
                        ]);
                      case 'logout':
                        if (context.mounted) AuthHelper.logout(context);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      key: Key('ceo_open_admin'),
                      value: 'admin',
                      child: ListTile(
                          dense: true, leading: Icon(Icons.space_dashboard_rounded), title: Text('Admin dashboard')),
                    ),
                    PopupMenuItem(
                      value: 'bluetooth',
                      child: ListTile(dense: true, leading: Icon(Icons.bluetooth_audio), title: Text('Bluetooth printer')),
                    ),
                    PopupMenuItem(
                      value: 'print',
                      child: ListTile(dense: true, leading: Icon(Icons.print), title: Text('Test print')),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'logout',
                      child: ListTile(dense: true, leading: Icon(Icons.exit_to_app), title: Text('Log out')),
                    ),
                  ],
                ),
              ),
              if (isTablet) const SizedBox(width: 8),
            ],
          ),
          body: BlocBuilder<CeoDashboardCubit, CeoDashboardState>(
            buildWhen: (a, b) => a.forbidden != b.forbidden,
            builder: (context, st) => st.forbidden
                ? CeoOnlyNotice(onOpenAdmin: () => openAdmin(context))
                : CeoPageBackground(
                    child: Column(children: [
                      if (widget.showAdminTabs) _CeoCommandBar(isTablet: isTablet),
                      _CeoTabBar(controller: _controller, tabs: _tabs, isTablet: isTablet),
                      Expanded(
                        child: TabBarView(
                          controller: _controller,
                          children: [for (final t in _tabs) t.page],
                        ),
                      ),
                    ]),
                  ),
          ),
        ),
    );
  }

  void _showAllReports(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => CeoAllReportsSheet(
          tabs: _tabs,
          current: _controller.index,
          onOpen: (i) {
            Navigator.of(context).pop();
            _openTab(i);
          },
        ),
      );
}

/// The web command bar: a white rounded card with "Quick Access" and the quick buttons.
class _CeoCommandBar extends StatelessWidget {
  const _CeoCommandBar({required this.isTablet});

  final bool isTablet;

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.fromLTRB(isTablet ? 16 : 8, 8, isTablet ? 16 : 8, 0),
        padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CeoLook.slate200.withValues(alpha: 0.8)),
          boxShadow: CeoLook.cardShadow,
        ),
        child: Row(children: [
          const Icon(Icons.auto_awesome_rounded, size: 12, color: CeoLook.amber500),
          const SizedBox(width: 4),
          Text('QUICK ACCESS',
              style: AppTypography.badgeText(color: CeoLook.slate400, fontWeight: FontWeight.w900)
                  .copyWith(fontSize: 9, letterSpacing: 0.8)),
          const SizedBox(width: 6),
          const Expanded(child: CeoQuickAccess(padding: EdgeInsets.fromLTRB(0, 4, 10, 2))),
        ]),
      );
}

/// The web report tab buttons: one rounded button per tab; the CEO tabs active in the dark CEO style with an
/// amber icon and a "CEO" badge, the Super Admin tabs active in their own colour; ‹ › go to the tab before / after.
class _CeoTabBar extends StatelessWidget {
  const _CeoTabBar({required this.controller, required this.tabs, required this.isTablet});

  final TabController controller;
  final List<CeoTab> tabs;
  final bool isTablet;

  void _step(int by) => controller.animateTo((controller.index + by) % tabs.length);

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.fromLTRB(isTablet ? 16 : 8, 8, isTablet ? 16 : 8, 0),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [CeoLook.slate50, Colors.white, CeoLook.slate50]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CeoLook.slate200.withValues(alpha: 0.8)),
          boxShadow: CeoLook.cardShadow,
        ),
        child: Row(children: [
          Expanded(
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) => TabBar(
                key: const Key('ceo_tab_bar'),
                controller: controller,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                indicator: const BoxDecoration(),
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                tabs: [
                  for (var i = 0; i < tabs.length; i++)
                    Tab(
                      height: isTablet ? 38 : 34,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        // the first Super Admin tab starts the second group
                        if (!tabs[i].ceo && i > 0 && tabs[i - 1].ceo) ...[
                          Container(width: 1, height: 18, color: CeoLook.slate200),
                          const SizedBox(width: 6),
                        ],
                        _TabButton(tab: tabs[i], active: controller.index == i, isTablet: isTablet),
                      ]),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: CeoLook.slate200),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _Chevron(key: const Key('ceo_tab_prev'), icon: Icons.chevron_left_rounded, tooltip: 'Previous report', onTap: () => _step(-1)),
              _Chevron(key: const Key('ceo_tab_next'), icon: Icons.chevron_right_rounded, tooltip: 'Next report', onTap: () => _step(1)),
            ]),
          ),
        ]),
      );
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.active, required this.isTablet});

  final CeoTab tab;
  final bool active;
  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    final color = tab.color ?? CeoLook.slate900;
    final iconColor = active ? (tab.ceo ? CeoLook.amber300 : Colors.white) : CeoLook.slate400;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: isTablet ? 6 : 5),
      decoration: BoxDecoration(
        color: active ? (tab.ceo ? null : color) : Colors.white,
        gradient: active && tab.ceo ? CeoLook.ceoTabGradient : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? (tab.ceo ? CeoLook.slate800 : color) : CeoLook.slate200.withValues(alpha: 0.8)),
        boxShadow: active
            ? [BoxShadow(color: (tab.ceo ? CeoLook.indigo800 : color).withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3))]
            : [BoxShadow(color: CeoLook.slate900.withValues(alpha: 0.03), blurRadius: 2, offset: const Offset(0, 1))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (tab.icon != null) ...[Icon(tab.icon, size: 13, color: iconColor), const SizedBox(width: 5)],
        Text(tab.label,
            style: TextStyle(
              fontSize: isTablet ? 13 : 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : CeoLook.slate600,
            )),
        if (tab.ceo) ...[const SizedBox(width: 5), CeoBadge(active: active)],
      ]),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron({super.key, required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(5), child: Icon(icon, size: 18, color: CeoLook.slate500)),
        ),
      );
}

/// Every tab of the CEO screen in a sheet: CEO reports as tiles, the Super Admin tabs as chips, and a search.
class CeoAllReportsSheet extends StatefulWidget {
  const CeoAllReportsSheet({super.key, required this.tabs, required this.current, required this.onOpen});

  final List<CeoTab> tabs;
  final int current;
  final ValueChanged<int> onOpen;

  @override
  State<CeoAllReportsSheet> createState() => _CeoAllReportsSheetState();
}

class _CeoAllReportsSheetState extends State<CeoAllReportsSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = [
      for (var i = 0; i < widget.tabs.length; i++)
        if (q.isEmpty || widget.tabs[i].label.toLowerCase().contains(q)) i,
    ];
    final ceo = shown.where((i) => widget.tabs[i].ceo).toList();
    final admin = shown.where((i) => !widget.tabs[i].ceo).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => Container(
        decoration: const BoxDecoration(
          color: AppTokens.surfaceCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: ListView(controller: controller, padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: AppTokens.surfaceBorder, borderRadius: BorderRadius.circular(999)),
            ),
          ),
          Text('All reports', style: AppTypography.heading2(color: AppTokens.textPrimary, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
            key: const Key('ceo_reports_search'),
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Find a report',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppTokens.surfacePage,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          if (ceo.isNotEmpty) ...[
            const SizedBox(height: 14),
            const CeoSubheading('CEO reports'),
            const SizedBox(height: 6),
            CeoGrid(columns: 3, spacing: 8, children: [
              for (final i in ceo) _tile(i),
            ]),
          ],
          if (admin.isNotEmpty) ...[
            const SizedBox(height: 14),
            CeoSubheading('Super Admin', hint: '${admin.length} tabs'),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final i in admin)
                ActionChip(
                  key: Key('ceo_report_${widget.tabs[i].label}'),
                  label: Text(widget.tabs[i].label),
                  backgroundColor: i == widget.current ? AppTokens.brandGradientStart : AppTokens.surfacePage,
                  labelStyle: AppTypography.bodySmall(
                      color: i == widget.current ? Colors.white : AppTokens.textPrimary, fontWeight: FontWeight.w600),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => widget.onOpen(i),
                ),
            ]),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Text('No report called "$_query"',
                  textAlign: TextAlign.center, style: AppTypography.bodySmall(color: AppTokens.textMuted)),
            ),
        ]),
      ),
    );
  }

  Widget _tile(int i) {
    final t = widget.tabs[i];
    final on = i == widget.current;
    return Material(
      color: on ? AppTokens.brandGradientStart : AppTokens.surfacePage,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('ceo_report_${t.label}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => widget.onOpen(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(children: [
            Icon(t.icon ?? Icons.dashboard_rounded, color: on ? Colors.white : AppTokens.brandGradientStart),
            const SizedBox(height: 6),
            Text(t.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.badgeText(color: on ? Colors.white : AppTokens.textPrimary, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

