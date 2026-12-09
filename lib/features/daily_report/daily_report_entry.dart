import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/utils/app_preferences.dart';

import 'daily_report_api.dart';
import 'daily_report_logic.dart';
import 'my_daily_report_page.dart';
import 'team_daily_reports_page.dart';

/// The Daily Report button on the Sales (CS) and Admin dashboards' app bars: "My Daily Report" for the CS roles
/// (100, 200, 300) and "Team Daily Reports" for Super Admin (100) or when the server lists a team for the person
/// (`GET /api/daily-reports/team` answers members only to a leader).
class DailyReportButton extends StatefulWidget {
  const DailyReportButton({super.key, this.isTablet = false, this.api, this.roleId});
  final bool isTablet;

  /// For tests; the app uses the registered [DailyReportApi] and the signed-in role.
  final DailyReportApi? api;
  final int? roleId;

  @override
  State<DailyReportButton> createState() => _DailyReportButtonState();
}

class _DailyReportButtonState extends State<DailyReportButton> {
  late final int _role = widget.roleId ?? AppPreferences.getRoleId();
  DailyReportApi? _api;
  bool _leader = false;

  bool get _mine => dailyReportRoleIds.contains(_role);
  bool get _team => _role == 100 || _leader;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? (sl.isRegistered<DailyReportApi>() ? sl<DailyReportApi>() : null);
    if (_role != 100) _checkLeader();
  }

  Future<void> _checkLeader() async {
    final api = _api;
    if (api == null) return;
    try {
      final day = await api.team(reportDay());
      if (mounted && day.members.isNotEmpty) setState(() => _leader = true);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report leader check');
    }
  }

  void _open(String which) {
    final api = _api;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => which == 'team' ? TeamDailyReportsPage(api: api) : MyDailyReportPage(api: api),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_api == null || (!_mine && !_team)) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      key: const ValueKey('daily-report-button'),
      tooltip: 'Daily report',
      icon: Icon(Icons.assignment_outlined, size: widget.isTablet ? 28 : 25),
      onSelected: _open,
      itemBuilder: (_) => [
        if (_mine)
          const PopupMenuItem(
              value: 'mine', child: ListTile(leading: Icon(Icons.assignment), title: Text('My Daily Report'))),
        if (_team)
          const PopupMenuItem(
              value: 'team', child: ListTile(leading: Icon(Icons.groups), title: Text('Team Daily Reports'))),
      ],
    );
  }
}
