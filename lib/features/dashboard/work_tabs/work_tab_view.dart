import 'package:flutter/material.dart';
import 'package:maleva/features/dashboard/common_tabs/driverleave/view/employee_leave_request_tab.dart';
import 'package:maleva/features/dashboard/common_tabs/inventoryreport/view/inventoryview_tab.dart';
import 'package:maleva/features/dashboard/common_tabs/salary/view/salary_tab.dart';
import 'package:maleva/features/dashboard/common_tabs/spotsaleorder/view/spotsaleorder_add.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/view/vesselreportview_tab.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/rti_route_activities_tab.dart';
import 'package:maleva/features/forwarding_agent/release_nos/release_nos_tab.dart';
import 'package:maleva/features/forwarding_requests/view/forwarding_requests_page.dart';
import 'package:maleva/features/ir_report/presentation/pages/ir_report_tab.dart';
import 'package:maleva/features/transaction/prealertview/view/prealertview_tab.dart';
import 'package:maleva/core/session/work_jobs.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/view/boarding_vsl_view.dart';

import 'seal_break_seal_tab.dart';
import 'work_tabs.dart';

/// The body of a work dashboard tab: the same widgets the dashboards showed before.
Widget workTabView(WorkTab tab) {
  switch (tab) {
    case WorkTab.vsl:
      return const VesselReportPage();
    case WorkTab.salary:
      return const SalaryTab();
    case WorkTab.spotSaleOrder:
      return const SpotSaleEntryPage();
    case WorkTab.irReport:
      return const IrReportTab();
    case WorkTab.inventoryReport:
      return const InventoryPage();
    case WorkTab.empLeave:
      return const EmployeeLeaveRequestTab();
    case WorkTab.rtiActivities:
      return const RtiRouteActivitiesTab();
    case WorkTab.releaseNos:
      // the agent's release nos per FW job, still to give or given (owner 2026-11-02)
      return const ReleaseNosTab();
    case WorkTab.fwRequests:
      // The planning list of Customer Service's forwarding requests (forwarding-requests-on-shared-java-api)
      return const ForwardingRequestsBody();
    case WorkTab.sealBreakSeal:
      return const SealBreakSealTab();
    case WorkTab.preAlert:
      // A boarding user: the vessels coming to their ports, in the VSL design (boarding-vsl-officer-view); the PDF form
      // one tap away. Others: the PDF form (ETA All, Delivery Done, own ports; boarding-pre-alert-tab).
      if (WorkJobs.current().isBoarding) return const _BoardingPreAlertTab();
      return const PreAlertReportBody(workMode: true);
  }
}

/// The boarding officer's Pre Alert tab: the coming vessels; PDF opens the Pre Alert form as before.
class _BoardingPreAlertTab extends StatelessWidget {
  const _BoardingPreAlertTab();

  @override
  Widget build(BuildContext context) => BoardingPreAlertView(
        onPdf: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Pre Alert PDF')),
              body: const PreAlertReportBody(workMode: true),
            ),
          ),
        ),
      );
}
