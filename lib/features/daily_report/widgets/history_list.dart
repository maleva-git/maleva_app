import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';

import '../daily_report_api.dart';
import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';

const int historyDays = 90;

/// Past reports of the last 90 days (no [employeeId] = my own); tapping one calls [onOpen].
class DrHistoryList extends StatefulWidget {
  const DrHistoryList({super.key, required this.api, required this.today, this.employeeId, required this.onOpen});
  final DailyReportApi api;
  final String today;
  final int? employeeId;
  final ValueChanged<DrHistoryRow> onOpen;

  @override
  State<DrHistoryList> createState() => _DrHistoryListState();
}

class _DrHistoryListState extends State<DrHistoryList> {
  List<DrHistoryRow>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final to = DateTime.parse(widget.today);
    try {
      final rows = await widget.api.history(
          employeeId: widget.employeeId,
          from: isoDay(to.subtract(const Duration(days: historyDays))),
          to: widget.today);
      if (mounted) setState(() => _rows = rows);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report history');
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return DrNotice(_error!);
    final rows = _rows;
    if (rows == null) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator(minHeight: 2));
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text('No past reports in the last $historyDays days.', style: TextStyle(color: context.mc.muted)),
      );
    }
    return Column(children: [
      for (final r in rows)
        Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 6),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10), side: BorderSide(color: context.mc.outline)),
          child: ListTile(
            dense: true,
            title: Text(dateLabel(r.reportDate), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: r.eodStatus.isEmpty ? null : Text(r.eodStatus, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Wrap(spacing: 4, children: [DrStatusChip(r.status), if (r.late) const DrStatusChip('LATE')]),
            onTap: () => widget.onOpen(r),
          ),
        ),
    ]);
  }
}
