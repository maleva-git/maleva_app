import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/session/app_session.dart';

import '../ir_permissions.dart';
import '../list/bloc/ir_list_bloc.dart';
import 'ir_list_page.dart';

/// The IR list as a dashboard tab. Drop `const IrReportTab()` into any
/// dashboard's TabBarView; it needs nothing from the dashboard.
///
/// TabBarView builds a page only when it is first shown, so the reports load
/// when the user opens the tab, not with the dashboard. The page is then kept
/// alive, so switching tabs does not reload the list or lose the filters.
class IrReportTab extends StatefulWidget {
  const IrReportTab({super.key});

  @override
  State<IrReportTab> createState() => _IrReportTabState();
}

class _IrReportTabState extends State<IrReportTab> with AutomaticKeepAliveClientMixin {
  late final IrPermissions _permissions = IrPermissions.forSession(sl<AppSession>());

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocProvider<IrListBloc>(
      create: (_) => sl<IrListBloc>()..add(const IrListStarted()),
      child: IrListView(permissions: _permissions),
    );
  }
}

/// The driver app's "Incident" tab (owner 2026-12-04): the driver files a new incident report and
/// sees the reports that name them. [driverId] is the DriverMaster id of the driver login; the
/// server keeps a driver to their own reports whatever the app sends (IrDriverAccess).
class IrDriverTab extends StatefulWidget {
  const IrDriverTab({super.key, required this.driverId});

  final int driverId;

  @override
  State<IrDriverTab> createState() => _IrDriverTabState();
}

class _IrDriverTabState extends State<IrDriverTab> with AutomaticKeepAliveClientMixin {
  late final IrPermissions _permissions = IrPermissions.forDriver(widget.driverId);

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocProvider<IrListBloc>(
      create: (_) => sl<IrListBloc>()..add(const IrListStarted()),
      child: IrListView(permissions: _permissions),
    );
  }
}
