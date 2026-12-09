import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/dashboard/common_tabs/driverleave/bloc/leave_bloc.dart';
import 'package:maleva/features/dashboard/common_tabs/driverleave/view/employee_leave_request_tab.dart';
import 'package:maleva/features/forwarding_requests/view/forwarding_requests_page.dart';
import 'package:maleva/features/ir_report/presentation/pages/ir_report_tab.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:maleva/features/truck_driver_details/truck_driver_details_page.dart';

import '../../../../menu/menulist.dart';
import '../../admin_dashboard/bloc/admin_tab_bloc.dart';
import '../../common_tabs/airfreightvessel/bloc/air_frieghtvessel_dashboard_bloc.dart';
import '../../common_tabs/airfreightvessel/view/air_frieghtvessel_dashboard_page.dart';
import '../../common_tabs/inventoryreport/bloc/inventoryreport_bloc.dart';
import '../../common_tabs/inventoryreport/data/inventoryreport_repository.dart';
import '../../common_tabs/inventoryreport/view/inventoryview_tab.dart';
import '../../common_tabs/spotsaleorder/bloc/spotsaleorder_bloc.dart';
import '../../common_tabs/spotsaleorder/data/spotsale_repository.dart';
import '../../common_tabs/spotsaleorder/view/spotsaleorder_add.dart';
import '../bloc/leader_cubit.dart';
import 'leader_overview_tab.dart';
import 'leader_widgets.dart';
import 'release_check_tab.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';

/// Forwarding Leader (role 1700) dashboard in the app (owner 2026-11-03): the leader's Overview and Release no check,
/// then every tab the forwarding team (role 1500) has — FW Requests, leave, VSL, spot sale order, inventory, IR report.
class ForwardingLeaderDashboard extends StatelessWidget {
  const ForwardingLeaderDashboard({super.key});

  static const tabs = ['Overview', 'Release no', 'FW Requests', 'EmpLeave', 'VSL', 'SpotsSaleOrder', 'InventoryReport', 'IR Report'];

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => LeaderCubit(sl<LeaderApi>())),
        BlocProvider(create: (_) => ReleaseCheckCubit(sl<LeaderApi>())),
        // the forwarding team's tabs need the same blocs as on their dashboard
        BlocProvider<AdminTabBloc>(create: (_) => AdminTabBloc()),
        BlocProvider(create: (context) => sl<VesselDashboardBloc>(param1: context)),
        BlocProvider(create: (_) => InventoryBloc(repository: sl<InventoryReportRepository>())),
        BlocProvider(create: (_) => SpotSaleBloc.form(repository: sl<SpotSaleRepository>())),
        BlocProvider<LeaveBloc>(create: (_) => sl<LeaveBloc>()),
      ],
      child: DefaultTabController(
        length: tabs.length,
        child: LayoutBuilder(builder: (context, c) {
          final isTablet = c.maxWidth >= 600;
          return Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: LeaderColors.page,
            appBar: CustomGradientAppBar(
              title: 'Forwarding Leader',
              isTablet: isTablet,
              actions: [
                NotificationBellButton(isTablet: isTablet),
                // Truck & Driver Details sheet (owner 2026-12-03)
                IconButton(
                  tooltip: 'Truck & Driver Details',
                  icon: Icon(Icons.badge_outlined, size: isTablet ? 28 : 25),
                  onPressed: () => Navigator.push(context, TruckDriverDetailsPage.route()),
                ),
                // Logout in the ⋮ menu, as on every dashboard (owner 2026-12-04)
        AppBarMoreMenu(isTablet: isTablet, showBluetooth: false, showTestPrint: false),
                if (isTablet) const SizedBox(width: 8),
              ],
            ),
            drawer: const Menulist(),
            body: Column(children: [
              _TabStrip(isTablet: isTablet),
              const Expanded(
                child: TabBarView(children: [
                  LeaderOverviewTab(),
                  ReleaseCheckTab(),
                  ForwardingRequestsBody(),
                  EmployeeLeaveRequestTab(),
                  VesselDashboard(),
                  SpotSaleEntryPage(),
                  InventoryPage(),
                  IrReportTab(),
                ]),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

/// The rounded tab strip, as on the other role dashboards.
class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.isTablet});

  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: isTablet ? 20 : 12, vertical: isTablet ? 12 : 10),
      padding: EdgeInsets.all(isTablet ? 8 : 6),
      decoration: BoxDecoration(
        color: LeaderColors.card,
        borderRadius: BorderRadius.circular(isTablet ? 36 : 30),
        boxShadow: const [BoxShadow(color: LeaderColors.shadow, blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(color: colour.AppColors.appBarColor, borderRadius: BorderRadius.circular(isTablet ? 28 : 25)),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: LeaderColors.onBrand,
        unselectedLabelColor: LeaderColors.text,
        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: isTablet ? 14 : 13),
        tabs: [for (final t in ForwardingLeaderDashboard.tabs) Tab(height: isTablet ? 42 : 36, text: t)],
      ),
    );
  }
}
