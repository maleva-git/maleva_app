import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_api.dart';
import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'add_job_sheet.dart';
import 'daily_report_parts.dart';
import 'pod_chase_view.dart';
import 'report_body.dart';

typedef DrPhotoPicker = Future<File?> Function(ImageSource source);

/// The camera / gallery, shrunk to about 1600 px JPEG before upload (the server takes 5 MB at most).
Future<File?> pickDailyReportPhoto(ImageSource source) async {
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
  return picked == null ? null : File(picked.path);
}

/// Today's report for the signed-in member: the typed boxes, Refresh, Save draft, Submit, Copy for WhatsApp and the
/// POD proof upload.
class DrMyReportEditor extends StatefulWidget {
  const DrMyReportEditor({super.key, required this.api, required this.report, this.pickPhoto = pickDailyReportPhoto});
  final DailyReportApi api;
  final DailyReport report;
  final DrPhotoPicker pickPhoto;

  @override
  State<DrMyReportEditor> createState() => _DrMyReportEditorState();
}

class _DrMyReportEditorState extends State<DrMyReportEditor> {
  late DailyReport _report = widget.report;
  late ReportDraft _draft = draftFrom(widget.report);
  bool _busy = false;

  bool get _editable => _report.editable;
  bool get _dirty => !sameDraft(_draft, draftFrom(_report));
  int get _podMissing => _editable ? podProofMissing(_report.figures).length : 0;

  void _toast(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs one server call with the buttons locked; the answer (my report as it is now) replaces the screen's.
  Future<DailyReport?> _run(Future<DailyReport> Function() call, String what) async {
    setState(() => _busy = true);
    try {
      final next = await call();
      if (mounted) setState(() => _report = next);
      return next;
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report $what');
      _toast('$e');
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _body([ReportDraft? d]) => saveBody(_report.reportDate, d ?? _draft);

  Future<void> _save() async {
    if (await _run(() => widget.api.save(_body()), 'save') != null) _toast('Draft saved');
  }

  Future<void> _refresh() async {
    final fresh = await _run(() => widget.api.refresh(_report.reportDate), 'refresh');
    if (fresh != null && mounted) {
      setState(() => _draft = mergeRefreshed(_draft, fresh));
      _toast('Figures refreshed');
    }
  }

  Future<void> _submit() async {
    if (_podMissing > 0) {
      _toast('${podBlockedMessage(_podMissing)} before Submit');
      return;
    }
    if (problemsUnanswered(_draft)) {
      _toast(problemsAnswerNeeded);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Submit the daily report'),
        content: const Text('Your leader will be told. You can still change it until your leader marks it Seen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true) return;
    if (await _run(() => widget.api.submit(_body()), 'submit') != null) _toast('Report submitted');
  }

  /// Unsaved changes are saved first, so the copied text matches the screen.
  Future<void> _copy() async {
    var text = _report.copyText;
    if (_editable && _dirty) {
      final saved = await _run(() => widget.api.save(_body()), 'save before copy');
      if (saved == null) return;
      text = saved.copyText;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _toast('Copied for WhatsApp');
  }

  /// A job added or removed by hand is saved at once, so the line is counted again by the server.
  Future<void> _saveJobs(ReportDraft next, String done) async {
    setState(() => _draft = next);
    if (await _run(() => widget.api.save(_body(next)), 'added job') != null) _toast(done);
  }

  LineEditing? _editing(String line) => _editable && _report.addedJobsReady
      ? LineEditing(
          busy: _busy,
          onAdd: () async {
            final job = await showAddJobSheet(context, widget.api, lineLabel: addableLines[line] ?? line);
            if (job != null) await _saveJobs(withAddedJob(_draft, line, job), '${job.jobNo} added');
          },
          onRemove: (id) => _saveJobs(withoutAddedJob(_draft, line, id), 'Job removed'),
        )
      : null;

  Future<void> _proof(DrPodRow row, ImageSource source) async {
    final File? file;
    try {
      file = await widget.pickPhoto(source);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report POD photo');
      _toast('The camera or gallery could not be opened.');
      return;
    }
    if (file == null || !mounted) return;
    if (await file.length() > 5 * 1024 * 1024) {
      _toast('The file is larger than 5 MB');
      return;
    }
    if (!mounted) return;
    final kind = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('What is this picture for ${row.jobNo}?'),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, 'PICTURE'),
              child: const Text('Picture of the request (asked for POD)')),
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, 'POD'), child: const Text('POD received (the POD itself)')),
        ],
      ),
    );
    if (kind == null) return;
    final done = await _run(
        () => widget.api.podProof(date: _report.reportDate, saleOrderId: row.saleOrderId, kind: kind, file: file!),
        'POD proof');
    if (done != null) {
      _toast(kind == 'POD'
          ? 'POD received for ${row.jobNo}. Change the job status to WAITING FOR BILLING when ready.'
          : 'Picture added for ${row.jobNo}');
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (_editable) ...[
            OutlinedButton.icon(
                onPressed: _busy ? null : _refresh,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh')),
            OutlinedButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Save draft')),
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: const Icon(Icons.send, size: 18),
              label: Text(_report.status == 'DRAFT' ? 'Submit' : 'Submit again'),
            ),
          ],
          OutlinedButton.icon(
              onPressed: _busy ? null : _copy,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy for WhatsApp')),
        ]),
        const SizedBox(height: 6),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        if (!_editable) const DrNotice('This report can no longer be changed.', tone: StatusTone.neutral),
        if (_editable && _dirty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('You have changes that are not saved.',
                style: TextStyle(fontSize: 12, color: context.mc.toneFg(StatusTone.warning))),
          ),
        if (_podMissing > 0)
          DrNotice('${podBlockedMessage(_podMissing)}. Add a photo under Billing and POD.', tone: StatusTone.danger),
        const SizedBox(height: 4),
        DrReportBody(
          report: _report,
          draft: _draft,
          editable: _editable,
          onChange: (next) => setState(() => _draft = next),
          editing: _editing,
          podEditing: PodEditing(busy: _busy, onProof: _proof),
          pickJob: () => showAddJobSheet(context, widget.api, lineLabel: 'this problem'),
          pickRef: widget.api.pick,
        ),
      ]);
}
