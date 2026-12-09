import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'daily_report_api.dart';
import 'daily_report_logic.dart';
import 'daily_report_models.dart';
import 'daily_report_trend_page.dart';
import 'daily_report_view_page.dart';
import 'widgets/daily_report_parts.dart';
import 'widgets/history_list.dart';

/// Team Daily Reports (rp1, same as the web page): the leader's people for one day with Submitted / Seen / Late /
/// Missing / Draft; open a report to read it and tick Seen with a comment; each member's past reports.
class TeamDailyReportsPage extends StatefulWidget {
  const TeamDailyReportsPage({super.key, this.api, this.today});
  final DailyReportApi? api;
  final String? today;

  @override
  State<TeamDailyReportsPage> createState() => _TeamDailyReportsPageState();
}

class _TeamDailyReportsPageState extends State<TeamDailyReportsPage> {
  late final DailyReportApi _api = widget.api ?? sl<DailyReportApi>();
  late final String _today = widget.today ?? reportDay();
  late String _date = _today;
  DrTeamDay? _day;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final asked = _date;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final day = await _api.team(asked);
      if (mounted && asked == _date) setState(() => _day = day);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Team daily reports load');
      if (mounted && asked == _date) setState(() => _error = '$e');
    } finally {
      if (mounted && asked == _date) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final last = DateTime.parse(_today);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_date),
      firstDate: last.subtract(const Duration(days: 365)),
      lastDate: last,
    );
    if (picked == null || isoDay(picked) == _date) return;
    setState(() {
      _date = isoDay(picked);
      _day = null;
    });
    _load();
  }

  Future<void> _openMember(DrTeamMember m) async {
    final id = m.reportId;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(m.status == 'ON_LEAVE'
              ? '${m.employeeName} is on leave this day.'
              : '${m.employeeName} has no report for this day.')));
      return;
    }
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => DailyReportViewPage(id: id, leader: true, api: _api)));
    if (mounted) _load();
  }

  void _openTrend(DrTeamMember m) => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => DailyReportTrendPage(
              api: _api, employeeId: m.employeeId, employeeName: m.employeeName, today: widget.today)));

  void _openHistory(DrTeamMember m) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: CustomGradientAppBar(title: '${m.employeeName}: past reports', showBackButton: true),
            body: ListView(padding: const EdgeInsets.all(12), children: [
              DrHistoryList(
                api: _api,
                today: _today,
                employeeId: m.employeeId,
                onOpen: (row) => Navigator.push(context,
                    MaterialPageRoute<void>(builder: (_) => DailyReportViewPage(id: row.id, leader: true, api: _api))),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final day = _day;
    final members = day?.members ?? const <DrTeamMember>[];
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Team Daily Reports',
        isTablet: MediaQuery.sizeOf(context).width >= 600,
        showBackButton: true,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
          Row(children: [
            Expanded(
              child: Text(day == null ? '' : '${toRead(members)} to read',
                  style: TextStyle(color: context.mc.muted, fontWeight: FontWeight.w600)),
            ),
            OutlinedButton.icon(
              key: const ValueKey('team-date'),
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today, size: 16),
              label: Text(dateLabel(_date)),
            ),
          ]),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) DrNotice(_error!),
          if (day != null && !day.sqlReady) const DrNotice('Daily report needs the rp1-01 SQL first.'),
          if (day != null && members.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('No team members to show.', style: TextStyle(color: context.mc.muted)),
            ),
          for (final m in sortTeam(members))
            DrTeamMemberCard(
              key: ValueKey('member-${m.employeeId}'),
              member: m,
              onOpen: () => _openMember(m),
              onHistory: () => _openHistory(m),
              onTrend: () => _openTrend(m),
            ),
        ]),
      ),
    );
  }
}

/// One member on the Team page (owner 2026-11-18): status, submitted time and the key numbers, red when above 0.
class DrTeamMemberCard extends StatelessWidget {
  const DrTeamMemberCard(
      {super.key, required this.member, required this.onOpen, required this.onHistory, this.onTrend});
  final DrTeamMember member;
  final VoidCallback onOpen;
  final VoidCallback onHistory;

  /// The member's week / month trend (owner 2026-11-18).
  final VoidCallback? onTrend;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final n = m.numbers;
    final mc = context.mc;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: mc.outline)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.employeeName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (m.submittedAt != null)
                    Text('Submitted ${timeOf(m.submittedAt)}', style: TextStyle(fontSize: 12, color: mc.muted)),
                ]),
              ),
              DrStatusChip(m.status),
              if (onTrend != null)
                IconButton(
                    key: ValueKey('member-trend-${m.employeeId}'),
                    tooltip: 'Trend',
                    icon: const Icon(Icons.trending_up),
                    onPressed: onTrend),
              IconButton(tooltip: 'Past reports', icon: const Icon(Icons.history), onPressed: onHistory),
            ]),
            if (m.status == 'ON_LEAVE' && n == null && m.problems == null)
              Text('On approved leave, no report needed', style: TextStyle(fontSize: 12, color: mc.muted))
            else if (n == null && m.problems == null)
              Text('No report yet', style: TextStyle(fontSize: 12, color: mc.muted))
            else
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (m.leaderRating != null)
                  DrRatingChip(m.leaderRating!, key: ValueKey('member-rating-${m.employeeId}')),
                if (m.problems != null) _problems(context, m.problems!, m.problemsOpen ?? 0),
                if (n != null) ...[
                  _number(context, 'Jobs created', n.jobsCreated, red: false),
                  if (n.sentToBilling != null) _number(context, 'To billing', n.sentToBilling!, red: false),
                  if (n.notReplied != null) _number(context, 'Not replied', n.notReplied!),
                  if (n.podMissing != null) _number(context, 'POD missing', n.podMissing!),
                  if (n.promised != null) _number(context, 'Promised', n.promised!),
                  if (n.tomorrowNoTruck != null) _number(context, 'Tomorrow no truck', n.tomorrowNoTruck!),
                ],
              ]),
          ]),
        ),
      ),
    );
  }

  /// "Problems 2 · 1 open" (owner 2026-11-18): red while the leader has not replied to one.
  Widget _problems(BuildContext context, int count, int open) {
    final mc = context.mc;
    final tone = open > 0 ? StatusTone.danger : StatusTone.neutral;
    final fg = open > 0 ? mc.toneFg(tone) : mc.muted;
    return Container(
      key: ValueKey('member-problems-${member.employeeId}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: 'Problems ', style: TextStyle(fontSize: 12, color: fg)),
        TextSpan(
            text: '$count', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: open > 0 ? fg : null)),
        if (open > 0)
          TextSpan(text: ' · $open open', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      ])),
    );
  }

  Widget _number(BuildContext context, String label, int value, {bool red = true}) {
    final tone = red && value > 0 ? StatusTone.danger : StatusTone.neutral;
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '$label ',
            style: TextStyle(fontSize: 12, color: tone == StatusTone.danger ? mc.toneFg(tone) : mc.muted)),
        TextSpan(
            text: '$value',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: tone == StatusTone.danger ? mc.toneFg(tone) : null)),
      ])),
    );
  }
}
