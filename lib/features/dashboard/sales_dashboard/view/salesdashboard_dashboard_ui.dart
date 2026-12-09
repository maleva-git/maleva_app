import 'package:flutter/material.dart';
import 'package:maleva/features/daily_report/daily_report_entry.dart';
import 'package:maleva/features/cs_job_board/cs_board_entry.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:maleva/features/truck_driver_details/truck_driver_details_page.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/menu/menulist.dart';
import '../../common_tabs/airfreightsales/view/airfreightsales_tab.dart';
import '../../common_tabs/enquiry/view/view/enquiry_tab.dart';
import '../../common_tabs/fuel/view/fuelreport_tab.dart';
import '../../common_tabs/paymentview/view/paymentview_tab.dart';
import '../../common_tabs/saleorderview/view/saleorderview_tab.dart';
import '../../common_tabs/transport/view/transportview_tab.dart';
import '../../common_tabs/vesselreport/view/vesselreportview_tab.dart';

import '../../common_tabs/sale_update/bloc/sale_update_bloc.dart';
import '../../common_tabs/sale_update/data/sale_update_repository.dart';
import '../../common_tabs/sale_update/view/sale_update_tab.dart';
import '../bloc/sales_bloc.dart';
import '../bloc/sales_state.dart';
import 'package:maleva/features/dashboard/common_tabs/driverleave/view/employee_leave_request_tab.dart';
import 'package:maleva/features/ir_report/presentation/pages/ir_report_tab.dart';
import 'package:maleva/features/forwarding_requests/view/forwarding_requests_page.dart';
import 'package:maleva/features/vessel_schedule/vessel_schedule_tab.dart';
import 'package:maleva/features/transaction/salesorder/view/view/sale_order_quick_actions.dart';
class SalesDashboardView extends StatelessWidget {
  final TabController tabController;
  final bool isTablet;
  const SalesDashboardView ({required this.tabController, required this.isTablet, super.key});

  @override

  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      appBar: _buildAppBar(context, isTablet),
      drawer: const Menulist(),
      body: Column(
        children: [
          // the CS Job Board, plain to see (owner 2026-11-20); the CS roles only
          CsJobBoardBar(isTablet: isTablet),
          // one tap to a new sale order, and the job list (owner 2026-12-05)
          SaleOrderQuickActions(isTablet: isTablet),
          _buildTabBar(isTablet),
          Expanded(child: _buildTabBarView(context)),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, bool isTablet){
    return CustomGradientAppBar(
      title: 'Sales',
      isTablet: isTablet,
      actions: [
        // the bell: unread notices and open vessel alerts (vessel-master-and-ptp-schedule)
        NotificationBellButton(isTablet: isTablet),
        // CS Daily Report (rp1): My Daily Report, and Team Daily Reports for leaders and Super Admin
        DailyReportButton(isTablet: isTablet),
        // CS Job Board (cs-board-v2): the same board as the web, for the CS roles 100, 200, 300
        CsJobBoardButton(isTablet: isTablet),
        // Truck & Driver Details sheet (the shared /api/truck-driver-details)
        IconButton(
          tooltip: 'Truck & Driver Details',
          icon: Icon(Icons.badge_outlined, size: isTablet ? 28 : 25),
          onPressed: () => Navigator.push(context, TruckDriverDetailsPage.route()),
        ),
        IconButton(
          icon: Icon(Icons.directions_boat_filled,
              size: isTablet ? 28 : 25),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const Saleorderview())),
        ),
        // Bluetooth printer, test print and Logout in a ⋮ menu so the bar fits a phone (owner 2026-12-04)
        AppBarMoreMenu(isTablet: isTablet),
        if (isTablet) const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildTabBar(bool isTablet) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isTablet ? 20 : 12,
        vertical: isTablet ? 12 : 10,
      ),
      padding: EdgeInsets.all(isTablet ? 0 : 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(isTablet ? 36 : 30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: isTablet ? 12 : 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TabBar(
          controller: tabController,
          isScrollable: true,
          indicator: BoxDecoration(
            color: colour.AppColors.appBarColor,
            borderRadius: BorderRadius.circular(isTablet ? 20 : 25),
          ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: colour.kNavy,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: isTablet ? 14 : 13,
        ),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: isTablet ? 14 : 13,
        ),
        tabs: [
          _tab('SALE UPDATE', isTablet),
          _tab('VESSEL SCHEDULE', isTablet),
          _tab('SALES', isTablet),
          _tab('VSL', isTablet),
          _tab('IR Report', isTablet),
          _tab('TRANSPORT', isTablet),
          _tab('ENQUIRY', isTablet),
          _tab('FUEL VIEW', isTablet),
          _tab('PaymentView', isTablet),
          _tab('EmpLeave', isTablet),
          _tab('MY FW REQ', isTablet),
        ],
      ),
    );
  }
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
  Widget _buildTabBarView(BuildContext context) {
    return BlocListener<SalesDashboardBloc, SalesDashboardState>(
        listener: (context, tabState) {
        switch (tabState.index) {
          case 0:
            // AirfreightSales bloc auto-loads in constructor, so do nothing.
            break;
        }
      },
        child: TabBarView(
          controller: tabController,
          children: [
            BlocProvider(
              create: (context) => SaleUpdateBloc(SaleUpdateRepository()),
              child: const SaleUpdateTab(),
            ),
            // the web's Vessel Schedule, with the vessel times changed on my jobs on top (change vessel-schedule-tab)
            const VesselScheduleTab(),
            const AirfreightSales(),
            const VesselReportPage(),
            const IrReportTab(),
            const TransportReportPage(),
            const EnquiryScreen(),
            const FuelDiffPage(),
            const PaymentPendingPage(),
          const EmployeeLeaveRequestTab(),
          // Customer Service's own forwarding requests (forwarding-requests-on-shared-java-api)
          const ForwardingRequestsBody(mine: true),
          ],
        ),
    );
  }

}