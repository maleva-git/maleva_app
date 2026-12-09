import 'package:flutter/material.dart';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/colors/colors.dart';
import '../../../../menu/menulist.dart';
import '../bloc/forwarding_agent_bloc.dart';
import '../bloc/forwarding_agent_state.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import '../../work_tabs/work_tab_view.dart';
import '../../work_tabs/work_tabs.dart';
import 'package:maleva/features/auth/presentation/mode_switch_button.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';

class ForwardingAgentMobileDashboard extends StatelessWidget {
  final TabController tabController;
  final List<WorkTab> tabs;
  final bool isTablet;
  const ForwardingAgentMobileDashboard({required this.tabController, required this.tabs, required this.isTablet, super.key});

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

  PreferredSizeWidget _buildAppBar(BuildContext context, bool isTablet) {
    return CustomGradientAppBar(
      title: 'Forwarding Agent',
      isTablet: isTablet,
      actions: [
        // the bell: unread notices and open vessel alerts (vessel-master-and-ptp-schedule)
        NotificationBellButton(isTablet: isTablet),
        // owner 2026-12-09: Incident Reports on every role's home
        IrReportButton(isTablet: isTablet),
        // Office mode -> Driver mode for an employee who also drives
        ModeSwitchButton(isTablet: isTablet),
        // Logout in the ⋮ menu, as on every dashboard (owner 2026-12-04)
        AppBarMoreMenu(isTablet: isTablet, showBluetooth: false, showTestPrint: false),
        if (isTablet) const SizedBox(width: 8),
      ],
    );
  }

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
        // Today's tabs, then the extra jobs' tabs (work_tabs.dart).
        tabs: [
          for (final tab in tabs) _tab(workTabLabel(tab, WorkDashboard.forwardingAgent), isTablet),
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
    return BlocListener<ForwardingAgentTabBloc, ForwardingAgentTabState>(
      listener: (context, tabState) {},
      child: TabBarView(
        controller: tabController,
        children: [
          for (final tab in tabs) workTabView(tab),
        ],
      ),
    );
  }
}
