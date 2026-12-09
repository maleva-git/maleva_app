import 'package:flutter/material.dart';

import 'ir_report_routes.dart';

/// The ⚠ app-bar button that opens Incident Reports (list, New IR, photos) from any home screen
/// (owner 2026-12-09: every role has IR in the app). Rights come from the signed-in role
/// ([IrPermissions.forSession]): Super Admin, Admin and GM change and delete any report, everyone else
/// adds and changes their own.
class IrReportButton extends StatelessWidget {
  const IrReportButton({super.key, this.isTablet = false});

  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('ir_report_button'),
      tooltip: 'Incident reports',
      icon: Icon(Icons.report_problem_outlined, size: isTablet ? 28 : 25),
      onPressed: () => Navigator.of(context).push(IrReportRoutes.list()),
    );
  }
}
