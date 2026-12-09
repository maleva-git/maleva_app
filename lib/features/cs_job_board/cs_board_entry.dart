import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/fleet/truck_api.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/lookups/job_type_api.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'cs_board_api.dart';
import 'cs_board_logic.dart';
import 'cs_board_models.dart';
import 'cs_board_page.dart';

/// The Job Board button on the Sales (CS) and Admin dashboards' app bars, next to Daily Report: the CS roles
/// (100, 200, 300), as the web route `/dashboard/customerservice/board`.
class CsJobBoardButton extends StatelessWidget {
  const CsJobBoardButton({super.key, this.isTablet = false, this.roleId});
  final bool isTablet;

  /// For tests; the app uses the signed-in role.
  final int? roleId;

  @override
  Widget build(BuildContext context) {
    final role = roleId ?? AppPreferences.getRoleId();
    if (!csBoardRoleIds.contains(role) || !sl.isRegistered<CsBoardApi>()) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('cs-job-board-button'),
      tooltip: 'Job Board',
      icon: Icon(Icons.view_agenda_outlined, size: isTablet ? 28 : 25),
      onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CsJobBoardPage())),
    );
  }
}

/// A clear "CS Job Board" button at the top of the Sales (CS) and Admin dashboards (owner 2026-11-20: the app bar
/// icon was easy to miss; the web has it on the Super Admin bar and first on the CS dashboard). The CS roles only.
class CsJobBoardBar extends StatelessWidget {
  const CsJobBoardBar({super.key, this.isTablet = false, this.roleId});
  final bool isTablet;

  /// For tests; the app uses the signed-in role.
  final int? roleId;

  @override
  Widget build(BuildContext context) {
    final role = roleId ?? AppPreferences.getRoleId();
    if (!csBoardRoleIds.contains(role) || !sl.isRegistered<CsBoardApi>()) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(isTablet ? 16 : 12, 8, isTablet ? 16 : 12, 2),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const ValueKey('cs-job-board-bar'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0284C7), // the web button's sky-600
            padding: EdgeInsets.symmetric(vertical: isTablet ? 14 : 11),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.view_agenda_outlined, size: 20),
          label: const Text('CS Job Board', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CsJobBoardPage())),
        ),
      ),
    );
  }
}

/// The pickers from the registered shared lookup APIs (customer options, job types, truck combo).
class RegisteredCsBoardLookups implements CsBoardLookups {
  @override
  Future<List<CsOption>> customers() async {
    if (!sl.isRegistered<CustomerApi>()) return const [];
    return [
      for (final m in await sl<CustomerApi>().options())
        if (JsonRead.integer(m['id']) > 0)
          CsOption(JsonRead.integer(m['id']),
              JsonRead.stringOrNull(m['customerName']) ?? JsonRead.stringOrNull(m['label']) ?? '#${m['id']}'),
    ];
  }

  @override
  Future<List<CsOption>> jobTypes() async {
    if (!sl.isRegistered<JobTypeApi>()) return const [];
    return [
      for (final m in await sl<JobTypeApi>().jobTypes())
        if (JsonRead.integer(m['id']) > 0) CsOption(JsonRead.integer(m['id']), JsonRead.string(m['name'])),
    ];
  }

  @override
  Future<List<CsOption>> trucks() async {
    if (!sl.isRegistered<TruckApi>()) return const [];
    return [
      for (final m in await sl<TruckApi>().combo())
        if (JsonRead.integer(JsonRead.field(m, 'Id')) > 0)
          CsOption(JsonRead.integer(JsonRead.field(m, 'Id')), JsonRead.string(JsonRead.field(m, 'AccountName'))),
    ];
  }
}
