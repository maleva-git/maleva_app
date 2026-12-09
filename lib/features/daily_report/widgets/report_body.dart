import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';
import 'follow_up_section.dart';
import 'pod_chase_view.dart';
import 'problems_section.dart';
import 'report_sections.dart';

/// The whole report, in the web's order: today in short, 1 header, needs attention, 2 enquiries, 3 today's jobs, 4 billing and POD,
/// 5 mail, tomorrow, 6 not changed, problems today, 7 follow-up, 8 remarks, work log. Read-only unless [editable] (the member's own report).
/// Lines whose value is 0 are hidden until "Show all lines" (owner 2026-11-18); section titles always show.
class DrReportBody extends StatefulWidget {
  const DrReportBody({
    super.key,
    required this.report,
    required this.draft,
    this.editable = false,
    this.onChange,
    this.editing,
    this.podEditing,
    this.showName = false,
    this.pickJob,
    this.pickRef,
    this.onReply,
  });

  final DailyReport report;
  final ReportDraft draft;
  final bool editable;
  final ValueChanged<ReportDraft>? onChange;
  final EditingFor? editing;
  final PodEditing? podEditing;
  final bool showName;

  /// The job search for a problem (the member's own editable report).
  final Future<DrJob?> Function()? pickJob;

  /// The driver / truck list for a problem's "Who / what" (the member's own editable report).
  final DrPickSearch? pickRef;

  /// The leader's reply on a problem (only when the report says [DailyReport.canReply]).
  final DrProblemReply? onReply;

  @override
  State<DrReportBody> createState() => _DrReportBodyState();
}

class _DrReportBodyState extends State<DrReportBody> {
  bool _showAll = false;
  final _sections = {
    for (final k in ['pod', 'mail', 'tomorrow', 'notChanged', 'problems', 'followUp'])
      k: GlobalKey(debugLabel: 'dr-$k'),
  };

  void _change(ReportDraft next) {
    if (widget.editable) widget.onChange?.call(next);
  }

  void _goTo(String section) {
    final ctx = _sections[section]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.05);
    }
  }

  Widget _at(String section, Widget child) => KeyedSubtree(key: _sections[section], child: child);

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final draft = widget.draft;
    final editable = widget.editable;
    final f = report.figures;
    return DrLinesScope(
      showAll: _showAll,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DrWorkSummary(report.workSummary),
        DrReportHeader(report: report, showName: widget.showName),
        DrAttentionBox(items: attentionItems(report, draft.yesterdayDone, draft), onTap: _goTo),
        if (f != null) ...[
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('dr-show-all-lines'),
              onPressed: () => setState(() => _showAll = !_showAll),
              icon: Icon(_showAll ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 16),
              label: Text(_showAll ? 'Hide empty lines' : 'Show all lines'),
            ),
          ),
          DrEnquirySection(
              enquiries: draft.enquiries,
              editable: editable,
              onChange: (list) => _change(draft.copyWith(enquiries: list))),
          DrTodayJobsSection(figures: f, editing: editable ? widget.editing : null),
          _at(
            'pod',
            DrBillingPodSection(
              figures: f,
              editing: editable ? widget.editing : null,
              chase: f.podChase == null
                  ? null
                  : DrPodChaseView(chase: f.podChase!, editing: editable ? widget.podEditing : null),
            ),
          ),
          _at('mail', DrMailSection(mail: f.mail)),
          _at('tomorrow', DrTomorrowSection(tomorrow: f.tomorrow)),
          _at('notChanged', DrNotChangedSection(figures: f)),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('No figures for this day.', style: TextStyle(color: context.mc.muted)),
          ),
        if (report.summaryReady)
          DrDaySummaryBox(
              value: draft.summaryText,
              editable: editable,
              onChange: (text) => _change(draft.copyWith(summaryText: text))),
        if (report.problemsReady)
          _at(
            'problems',
            DrProblemsSection(
              draft: draft,
              editable: editable,
              onChange: _change,
              pickJob: editable ? widget.pickJob : null,
              pickRef: editable ? widget.pickRef : null,
              onReply: report.canReply ? widget.onReply : null,
            ),
          ),
        _at(
          'followUp',
          DrFollowUpSection(
              yesterday: yesterdayItems(report.yesterdayFollowUp), draft: draft, editable: editable, onChange: _change),
        ),
        DrRemarksBox(
            value: draft.remarksText,
            editable: editable,
            onChange: (text) => _change(draft.copyWith(remarksText: text))),
        if (f?.workLog != null) DrWorkLogSection(entries: f!.workLog!),
      ]),
    );
  }
}
