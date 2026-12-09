import 'package:flutter/material.dart';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_bar.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../work_tabs/work_tab_view.dart';
import '../../work_tabs/work_tabs.dart';
import 'package:maleva/features/auth/presentation/mode_switch_button.dart';
import '../../../../core/colors/colors.dart';
import '../../../../menu/menulist.dart';
import '../../common_tabs/saleorderview/view/saleorderview_tab.dart';
import '../bloc/boarding_bloc.dart';
import '../bloc/boarding_state.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';


class BoardingMobileDashboard extends StatelessWidget {
  final TabController tabController;
  final List<WorkTab> tabs;
  final bool isTablet;
  const BoardingMobileDashboard({required this.tabController, required this.tabs, required this.isTablet, super.key});

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      appBar: _buildAppBar(context, isTablet),
      drawer: const Menulist(),
      body: Column(
        children: [
          // Warehouse Stock In for boarding officers (owner 2026-11-26)
          WarehouseStockBar(isTablet: isTablet),
          _buildTabBar(isTablet),
          Expanded(child: _buildTabBarView(context)),
        ],
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(BuildContext context, bool isTablet) {
    return CustomGradientAppBar(
      title: 'Boarding',
      isTablet: isTablet,
      actions: [
        // the bell: unread notices and open vessel alerts (vessel-master-and-ptp-schedule)
        NotificationBellButton(isTablet: isTablet),
        // owner 2026-12-09: Incident Reports on every role's home
        IrReportButton(isTablet: isTablet),
        // Office mode -> Driver mode for an employee who also drives
        ModeSwitchButton(isTablet: isTablet),
        IconButton(
          icon: Icon(Icons.directions_boat_filled,
              size: isTablet ? 28 : 25, ),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => Saleorderview())),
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
            color: Colors.black.withOpacity(0.06),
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
        // Today's tabs for the role, then the extra jobs' tabs (work_tabs.dart).
        tabs: [
          for (final tab in tabs) _tab(workTabLabel(tab, WorkDashboard.boarding), isTablet),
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
    return BlocListener<BoardingTabBloc, BoardingTabState>(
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
        children: [
          for (final tab in tabs) workTabView(tab),
        ],
      ),
    );
  }
}
