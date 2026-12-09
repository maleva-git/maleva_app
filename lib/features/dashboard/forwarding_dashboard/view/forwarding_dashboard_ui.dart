import 'package:maleva/features/truck_driver_details/truck_driver_details_page.dart';
import 'package:flutter/material.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/colors/colors.dart';
import '../../../../menu/menulist.dart';
import '../../common_tabs/forwardingreport/view/forwardingreport_tab.dart';
import '../../common_tabs/saleorderview/view/saleorderview_tab.dart';
import '../../common_tabs/unrelease/view/unrelease_tab.dart';
import '../../common_tabs/unreleasesmk/view/unreleasesmk_tab.dart';
import '../../common_tabs/vesselreport/view/vesselreportview_tab.dart';
import '../bloc/forwarding_bloc.dart';
import '../bloc/forwarding_state.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/dashboard/common_tabs/driverleave/view/employee_leave_request_tab.dart';
import 'package:maleva/features/ir_report/presentation/pages/ir_report_tab.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';


class ForwardingMobileDashboard extends StatelessWidget {
  final TabController tabController;
  final bool isTablet;
  const ForwardingMobileDashboard({required this.tabController, required this.isTablet, super.key});

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      appBar: _buildAppBar(context, isTablet),
      drawer: const Menulist(),
      body: Column(
        children: [
          _buildTabBar(isTablet),
          Expanded(child: _buildTabBarView(context)),
        ],
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(BuildContext context, bool isTablet) {
    return CustomGradientAppBar(
      title: 'Forwarding',
      isTablet: isTablet,
      actions: [
        // the bell: unread notices and open vessel alerts (vessel-master-and-ptp-schedule)
        NotificationBellButton(isTablet: isTablet),
        // Truck & Driver Details sheet (owner 2026-12-03: the forwarding team sees it too)
        IconButton(
          tooltip: 'Truck & Driver Details',
          icon: Icon(Icons.badge_outlined, size: isTablet ? 28 : 25),
          onPressed: () => Navigator.push(context, TruckDriverDetailsPage.route()),
        ),
        IconButton(
          icon: Icon(Icons.directions_boat_filled,
              size: isTablet ? 28 : 25, ),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const Saleorderview())),
        ),
        // Bluetooth printer, test print, Logout in a ⋮ menu so the bar fits a phone (owner 2026-12-04)
        AppBarMoreMenu(isTablet: isTablet),
        if (isTablet) const SizedBox(width: 8),
      ],
    );
  }

  // ── TabBar ────────────────────────────────────────────────────────────
// ✅ Step 2: _buildTabBar() method-ல container size மாத்து
  Widget _buildTabBar(bool isTablet) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? 20 : 12,
        vertical:   isTablet ? 12 : 10,
      ),
      padding: EdgeInsets.all(isTablet ? 8 : 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isTablet ? 36 : 30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: isTablet ? 12 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TabBar(
        controller: tabController,
        isScrollable: true,
        indicator: BoxDecoration(
          color: AppColors.appBarColor,
          borderRadius: BorderRadius.circular(isTablet ? 28 : 25),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: const Color(0xFF1A2E5A),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: isTablet ? 14 : 13,
        ),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: isTablet ? 14 : 13,
        ),
        tabs: [

          _tab('FW Report',       isTablet),  //0 counts over SaleOrderForwarding, as the web dashboard/forwarding
          _tab('VSL',             isTablet),  //1
          _tab('K-1,2,3',             isTablet),  //2
          _tab('K8',             isTablet),  //3
          _tab('IR Report', isTablet),

          _tab('EmpLeave', isTablet),
        ],
      ),
    );
  }

  // ── Tab item ──────────────────────────────────────────────────────────
// ✅ Step 1: _tab() method-ல isTablet add பண்ணு
  Tab _tab(String text, bool isTablet) => Tab(
    height: isTablet ? 42 : null,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 6 : 2,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: isTablet ? 14 : 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
  // ── TabBarView ────────────────────────────────────────────────────────
  Widget _buildTabBarView(BuildContext context) {
    return BlocListener<ForwardingTabBloc, ForwardingTabState>(
      listener: (context, tabState) {
        switch (tabState.index) {
          case 0:
            
            break;
          case 6:
            
            break;
        }
      },
      child: TabBarView(
        controller: tabController,
        children: const [

          ForwardingReportPage(),  //0
          VesselReportPage(),  //1
          UnReleasePage(),  //1
          UnReleaseSMKPage(),  //1
          IrReportTab(),

          EmployeeLeaveRequestTab(),
        ],
      ),
    );
  }
}
