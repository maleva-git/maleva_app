import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';

import '../daily_report_api.dart';
import '../daily_report_models.dart';

/// "Add a job" to a report line: search the company's jobs by number (3 letters or more) and pick one.
Future<DrJob?> showAddJobSheet(BuildContext context, DailyReportApi api, {required String lineLabel}) =>
    showModalBottomSheet<DrJob>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _AddJobSheet(api: api, lineLabel: lineLabel),
      ),
    );

class _AddJobSheet extends StatefulWidget {
  const _AddJobSheet({required this.api, required this.lineLabel});
  final DailyReportApi api;
  final String lineLabel;

  @override
  State<_AddJobSheet> createState() => _AddJobSheetState();
}

class _AddJobSheetState extends State<_AddJobSheet> {
  final _q = TextEditingController();
  List<DrJob> _jobs = const [];
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.length < 3) {
      setState(() => _message = 'Type 3 letters or more of the job number.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final jobs = await widget.api.jobSearch(q);
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
        _message = jobs.isEmpty ? 'No job found.' : null;
      });
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report job search');
      if (mounted) setState(() => _message = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Add a job to ${widget.lineLabel}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(hintText: 'Job number', isDense: true),
                  onSubmitted: (_) => _search(),
                ),
              ),
              IconButton(tooltip: 'Search', onPressed: _busy ? null : _search, icon: const Icon(Icons.search)),
            ]),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!, style: TextStyle(color: context.mc.muted)),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
              child: ListView(shrinkWrap: true, children: [
                for (final j in _jobs)
                  ListTile(
                    dense: true,
                    title: Text(j.jobNo),
                    subtitle: Text([j.vessel, j.status].whereType<String>().join(' · ')),
                    onTap: () => Navigator.pop(context, j),
                  ),
              ]),
            ),
          ]),
        ),
      );
}
