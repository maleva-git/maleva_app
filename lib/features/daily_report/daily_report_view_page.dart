import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'daily_report_api.dart';
import 'daily_report_logic.dart';
import 'daily_report_models.dart';
import 'widgets/daily_report_parts.dart';
import 'widgets/report_body.dart';

/// One report by id, read-only (`GET /api/daily-reports/{id}`): a past report of mine, or a team member's for the
/// leader, who can tick Seen with a comment ([leader]).
class DailyReportViewPage extends StatefulWidget {
  const DailyReportViewPage({super.key, required this.id, this.leader = false, this.api});
  final int id;
  final bool leader;
  final DailyReportApi? api;

  @override
  State<DailyReportViewPage> createState() => _DailyReportViewPageState();
}

class _DailyReportViewPageState extends State<DailyReportViewPage> {
  late final DailyReportApi _api = widget.api ?? sl<DailyReportApi>();
  DailyReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.byId(widget.id);
      if (mounted) setState(() => _report = r);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report by id');
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// The leader's reply on one problem; the answer (the report as it is now) replaces the screen's.
  Future<bool> _reply(String key, String reply) async {
    final id = _report?.id;
    if (id == null) return false;
    try {
      final next = await _api.replyProblem(id, key, reply);
      if (mounted) {
        setState(() => _report = next);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reply saved')));
      }
      return true;
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report problem reply');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return false;
    }
  }

  Future<void> _copy() async {
    final text = _report?.copyText ?? '';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied for WhatsApp')));
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: r == null ? 'Daily Report' : r.employeeName,
        isTablet: MediaQuery.sizeOf(context).width >= 600,
        showBackButton: true,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
        if (_error != null) DrNotice(_error!),
        if (r == null && _error == null) const LinearProgressIndicator(minHeight: 2),
        if (r != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
                onPressed: _copy, icon: const Icon(Icons.copy, size: 18), label: const Text('Copy for WhatsApp')),
          ),
          const SizedBox(height: 8),
          DrReportBody(report: r, draft: draftFrom(r), showName: true, onReply: _reply),
          if (widget.leader) DrSeenBox(api: _api, report: r, onSeen: (next) => setState(() => _report = next)),
        ],
      ]),
    );
  }
}

/// Leader: tick Seen with an optional comment and an optional rating (Good / OK / Needs work, owner 2026-11-18; shown
/// only when the report says [DailyReport.ratingReady]); the member is told. Once Seen the report is locked.
class DrSeenBox extends StatefulWidget {
  const DrSeenBox({super.key, required this.api, required this.report, required this.onSeen});
  final DailyReportApi api;
  final DailyReport report;
  final ValueChanged<DailyReport> onSeen;

  @override
  State<DrSeenBox> createState() => _DrSeenBoxState();
}

class _DrSeenBoxState extends State<DrSeenBox> {
  late final _comment = TextEditingController(text: widget.report.leaderComment ?? '');
  late String? _rating = widget.report.leaderRating;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _mark() async {
    final id = widget.report.id;
    if (id == null) return;
    setState(() => _busy = true);
    try {
      final next = await widget.api.seen(id, _comment.text.trim(), rating: widget.report.ratingReady ? _rating : null);
      widget.onSeen(next);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked as seen')));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report seen');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    if (r.status == 'SEEN' || r.id == null) return const SizedBox.shrink();
    if (r.status != 'SUBMITTED') {
      return Text('This report is still a draft; it can be marked Seen after it is submitted.',
          style: TextStyle(color: context.mc.muted));
    }
    return DrSection(title: 'Mark as seen', children: [
      TextField(
        key: const ValueKey('leader-comment'),
        controller: _comment,
        maxLength: 1000,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Comment (optional)', border: OutlineInputBorder()),
      ),
      if (r.ratingReady) ...[
        Text('Rating (optional)', style: TextStyle(fontSize: 13, color: context.mc.muted)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final e in ratingLabels.entries)
            ChoiceChip(
              key: ValueKey('rating-${e.key}'),
              label: Text(e.value),
              selected: _rating == e.key,
              onSelected: _busy ? null : (on) => setState(() => _rating = on ? e.key : null),
            ),
        ]),
        const SizedBox(height: 4),
      ],
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: _busy ? null : _mark,
          icon: const Icon(Icons.check),
          label: const Text('Mark as seen'),
        ),
      ),
    ]);
  }
}
