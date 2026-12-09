import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';

/// Gives the add / remove controls of one line, or null when the line cannot be edited.
typedef EditingFor = LineEditing? Function(String line);

/// 1. Header: date, name, due time, status, late; the leader's comment and rating (owner 2026-11-18: no EOD status
/// line, no tiles; "Today in short" and "Needs attention" give the day).
class DrReportHeader extends StatelessWidget {
  const DrReportHeader({super.key, required this.report, this.showName = false});
  final DailyReport report;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12, color: context.mc.muted);
    return DrSection(
      title: showName ? '${report.employeeName} · ${dateLabel(report.reportDate)}' : dateLabel(report.reportDate),
      children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DrStatusChip(report.status),
          if (isLate(report)) const DrStatusChip('LATE'),
          Text('Due ${timeOf(report.dueAt).isEmpty ? '20:00' : timeOf(report.dueAt)}', style: muted),
          if (report.submittedAt != null) Text('Submitted ${timeOf(report.submittedAt)}', style: muted),
          if (report.seenAt != null)
            Text('Seen ${timeOf(report.seenAt)}${report.seenByName != null ? ' by ${report.seenByName}' : ''}',
                style: muted),
        ]),
        if (report.leaderComment != null) ...[
          const SizedBox(height: 8),
          DrNotice('Leader: ${report.leaderComment}', tone: StatusTone.success),
        ],
        if (report.leaderRating != null) ...[
          SizedBox(height: report.leaderComment != null ? 0 : 8),
          DrRatingChip(report.leaderRating!, long: true, key: const Key('dr-leader-rating')),
        ],
      ],
    );
  }
}

/// 2. Enquiries: new customer mails with no job yet; keep or remove each, add one by hand.
class DrEnquirySection extends StatelessWidget {
  const DrEnquirySection({super.key, required this.enquiries, required this.editable, required this.onChange});
  final List<DrEnquiry> enquiries;
  final bool editable;
  final ValueChanged<List<DrEnquiry>> onChange;

  Future<void> _add(BuildContext context) async {
    final customer = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Add an enquiry'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: customer, decoration: const InputDecoration(labelText: 'Customer')),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && customer.text.trim().isNotEmpty) {
      onChange([
        ...enquiries,
        DrEnquiry(
            key: 'manual-${DateTime.now().millisecondsSinceEpoch}',
            customer: customer.text.trim(),
            subject: note.text.trim(),
            kept: true,
            manual: true),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) => DrSection(
        title: 'Enquiries',
        count: enquiries.where((e) => e.kept).length,
        children: [
          if (enquiries.isEmpty)
            Text('No new customer mail without a job today.', style: TextStyle(color: context.mc.muted)),
          for (final e in enquiries)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: e.kept,
              onChanged: editable
                  ? (v) => onChange([for (final x in enquiries) x.key == e.key ? x.withKept(v ?? false) : x])
                  : null,
              title: Text(
                '${e.customer.isEmpty ? 'Unknown customer' : e.customer}${e.subject.isNotEmpty ? ' - ${e.subject}' : ''}',
                style: TextStyle(decoration: e.kept ? null : TextDecoration.lineThrough),
              ),
              subtitle: Text([if (e.manual) 'added by hand', if (e.mailbox != null) e.mailbox!].join(' · ')),
            ),
          if (editable)
            TextButton.icon(
                onPressed: () => _add(context),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add enquiry')),
        ],
      );
}

/// 3. Today's jobs: created, onboarding, truck collection, sent to billing (older reports: completed), status changes.
class DrTodayJobsSection extends StatelessWidget {
  const DrTodayJobsSection({super.key, required this.figures, this.editing});
  final DrFigures figures;
  final EditingFor? editing;

  @override
  Widget build(BuildContext context) {
    final completed = figures.jobsCompleted ?? DrCountJobs.empty;
    final sent = figures.sentToBilling;
    final changes = figures.statusChanges ?? DrCountJobs.empty;
    return DrSection(title: "Today's jobs", children: [
      DrFigureLine(
          label: 'Jobs created',
          value: '${figures.jobsCreated.count}',
          jobs: figures.jobsCreated.jobs,
          info: lineInfo['jobsCreated']),
      DrFigureLine(
          label: 'Onboarding planned today',
          value: planValue(figures.onboardingToday),
          jobs: figures.onboardingToday.jobs,
          info: lineInfo['onboardingToday'],
          editing: editing?.call('onboardingToday')),
      DrFigureLine(
          label: 'Truck collection planned today',
          value: planValue(figures.collectionToday),
          jobs: figures.collectionToday.jobs,
          info: lineInfo['collectionToday'],
          editing: editing?.call('collectionToday')),
      // Owner 2026-11-18: the CS team's last step is WAITING FOR BILLING; older reports keep "Jobs completed".
      if (sent != null)
        DrFigureLine(
            key: const Key('dr-sent-to-billing'),
            label: 'Sent to billing',
            value: '${sent.count}',
            jobs: sent.jobs,
            info: lineInfo['sentToBilling'])
      else
        DrFigureLine(
            label: 'Jobs completed',
            value: '${completed.count}',
            jobs: completed.jobs,
            info: lineInfo['jobsCompleted'],
            editing: editing?.call('jobsCompleted')),
      DrFigureLine(
          label: 'Status changes', value: '${changes.count}', jobs: changes.jobs, info: lineInfo['statusChanges']),
    ]);
  }
}

/// 4. Billing and POD: pending billing, waiting for POD, late to billing, and the POD chase ([chase]).
class DrBillingPodSection extends StatelessWidget {
  const DrBillingPodSection({super.key, required this.figures, this.editing, this.chase});
  final DrFigures figures;
  final EditingFor? editing;
  final Widget? chase;

  @override
  Widget build(BuildContext context) {
    final late = figures.lateToBilling ?? DrCountJobs.empty;
    final pod = figures.podChase;
    final total = pod?.count ?? figures.podPending.count;
    final moved = pod == null ? 0 : podMovedToday(pod);
    return DrSection(title: 'Billing and POD', children: [
      DrFigureLine(
          label: 'Pending billing',
          value: '${figures.pendingBilling.count}',
          jobs: figures.pendingBilling.jobs,
          info: lineInfo['pendingBilling'],
          editing: editing?.call('pendingBilling')),
      Padding(
        padding: const EdgeInsets.only(left: 18, top: 4, bottom: 4),
        child: Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              const TextSpan(text: 'Waiting for POD (total): '),
              TextSpan(
                  text: '$total',
                  style: TextStyle(fontWeight: FontWeight.w800, color: total == 0 ? context.mc.faint : null)),
              if (pod != null && total > 0)
                TextSpan(
                    text: ' - of which moved today: $moved${moved > 0 ? ' (proof needed)' : ''}',
                    style: TextStyle(color: context.mc.muted, fontSize: 13)),
            ])),
          ),
          DrInfoTip(lineInfo['waitingPod']!),
        ]),
      ),
      DrFigureLine(
          label: 'Late to billing (over 24 h)',
          value: '${late.count}',
          jobs: late.jobs,
          info: lineInfo['lateToBilling'],
          editing: editing?.call('lateToBilling')),
      if (chase != null) chase!,
    ]);
  }
}

/// 5. Mail: the member's own mailboxes, customer mails received 06:00-20:00. Owner 2026-11-18 ("only 6 mails?"): the
/// whole mailbox in one line, the mails that needed the member's reply once each with a status, the colleague mails
/// folded, then promises (owner 2026-11-18: the "Follow-up" line, matched by sender domain only, is removed).
class DrMailSection extends StatelessWidget {
  const DrMailSection({super.key, required this.mail});
  final DrMailFigures? mail;

  @override
  Widget build(BuildContext context) {
    final m = mail;
    if (m == null) return const SizedBox.shrink();
    final counts = drMailCounts(m);
    return DrSection(
      title: 'Mail (${timeOf(m.windowFrom)}-${timeOf(m.windowTo)})',
      count: m.ready ? m.received : null,
      children: [
        if (m.mailboxes.isNotEmpty)
          Text(m.mailboxes.join(', '), style: TextStyle(fontSize: 12, color: context.mc.muted)),
        if (!m.ready)
          Text(m.note ?? 'Mail is not available.', style: TextStyle(color: context.mc.muted))
        else ...[
          if (counts != null) DrMailCountTable(counts),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(children: [
              Expanded(
                child: Text.rich(
                  key: const Key('dr-mail-needed'),
                  TextSpan(children: [
                    TextSpan(
                        text: counts == null ? 'Needed your reply: ' : 'Mails that needed your reply: ',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(text: '${m.received}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (m.received > 0 && counts == null) TextSpan(text: ' — ${drNeededLine(m)}'),
                  ]),
                ),
              ),
              DrInfoTip(lineInfo['mailNeeded']!),
            ]),
          ),
          for (final x in m.mails) DrMailStatusRow(x),
          if ((m.overnight?.count ?? 0) > 0)
            DrMailLine(
                key: const Key('dr-mail-overnight'),
                label: 'Last night (20:00–06:00)',
                value: overnightLine(m),
                mails: m.overnight!.mails,
                info: lineInfo['mailOvernight']!,
                statusRows: true),
          if (m.notYours != null)
            DrMailLine(
                label: 'Colleague / copied mails',
                value: '${m.notYours!.count}',
                mails: m.notYours!.mails,
                info: lineInfo['mailNotYours']!,
                note: 'for a colleague / only copied · not counted for you'),
          DrMailLine(
              label: 'Promised, no update',
              value: '${m.promised.count}',
              mails: m.promised.mails,
              info: lineInfo['mailPromised']!),
          if (m.note != null) Text(m.note!, style: TextStyle(fontSize: 12, color: context.mc.muted)),
        ],
      ],
    );
  }
}

/// 6. Not changed: my jobs whose status did not change in time.
class DrNotChangedSection extends StatelessWidget {
  const DrNotChangedSection({super.key, required this.figures});
  final DrFigures figures;

  @override
  Widget build(BuildContext context) {
    final notChanged = figures.notChanged ?? figures.stuck;
    return DrSection(title: 'Not changed', count: notChanged.count, info: lineInfo['notChanged'], children: [
      if (figures.stuck.count == 0)
        Text('ALL CHANGED', style: TextStyle(fontWeight: FontWeight.w800, color: context.mc.toneFg(StatusTone.success)))
      else
        DrFigureLine(label: 'Status not changed in time', value: '${notChanged.count}', jobs: notChanged.jobs),
    ]);
  }
}

/// "Needs attention" (owner 2026-11-18): under the header, only the numbers above 0, each row taps to its section;
/// none = "All clear today".
class DrAttentionBox extends StatelessWidget {
  const DrAttentionBox({super.key, required this.items, this.onTap});
  final List<DrAttention> items;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    if (items.isEmpty) {
      return Container(
        key: const Key('dr-all-clear'),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: mc.toneBg(StatusTone.success), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.check_circle_outline, size: 18, color: mc.toneFg(StatusTone.success)),
          const SizedBox(width: 8),
          Text('All clear today', style: TextStyle(fontWeight: FontWeight.w700, color: mc.toneFg(StatusTone.success))),
        ]),
      );
    }
    final fg = mc.toneFg(StatusTone.danger);
    return Container(
      key: const Key('dr-attention'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: mc.toneBg(StatusTone.danger),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Needs attention', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
        const SizedBox(height: 4),
        for (final a in items)
          InkWell(
            key: ValueKey('dr-attention-${a.key}'),
            onTap: onTap == null ? null : () => onTap!(a.section),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(a.label, style: TextStyle(color: fg))),
                Text('${a.value}', style: TextStyle(fontWeight: FontWeight.w800, color: fg)),
                Icon(Icons.chevron_right, size: 18, color: fg),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Tomorrow (owner 2026-11-18): my jobs onboarding, pickup or delivery tomorrow, with the truck from Planning.
class DrTomorrowSection extends StatelessWidget {
  const DrTomorrowSection({super.key, required this.tomorrow});
  final DrTomorrow? tomorrow;

  @override
  Widget build(BuildContext context) {
    final t = tomorrow;
    if (t == null) return const SizedBox.shrink();
    return DrSection(
      title: 'Tomorrow (${dayShort(t.day)})',
      count: t.total,
      info: lineInfo['tomorrow'],
      children: [
        if (t.noTruck > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(noTruckLine(t.noTruck),
                key: const Key('dr-tomorrow-no-truck'),
                style: TextStyle(fontWeight: FontWeight.w700, color: context.mc.toneFg(StatusTone.danger))),
          ),
        if (t.total == 0)
          Text('No onboarding, pickup or delivery tomorrow.', style: TextStyle(color: context.mc.muted)),
        DrFigureLine(label: 'Onboarding', value: '${t.onboarding.count}', jobs: t.onboarding.jobs),
        DrFigureLine(label: 'Pickup', value: '${t.pickup.count}', jobs: t.pickup.jobs),
        DrFigureLine(label: 'Delivery', value: '${t.delivery.count}', jobs: t.delivery.jobs),
      ],
    );
  }
}

/// Work log (owner 2026-11-18): the member's whole day in time order, read-only; the first [workLogFolded] rows, then
/// "Show all N".
class DrWorkLogSection extends StatefulWidget {
  const DrWorkLogSection({super.key, required this.entries});
  final List<DrWorkLogEntry> entries;

  @override
  State<DrWorkLogSection> createState() => _DrWorkLogSectionState();
}

class _DrWorkLogSectionState extends State<DrWorkLogSection> {
  bool _all = false;

  static IconData _icon(String kind) => switch (kind) {
        'JOB_CREATED' => Icons.add_box_outlined,
        'STATUS' => Icons.swap_horiz,
        'MAIL_REPLY' => Icons.reply_outlined,
        'QUOTE' => Icons.request_quote_outlined,
        'FORWARDING' => Icons.local_shipping_outlined,
        'POD_PROOF' => Icons.fact_check_outlined,
        _ => Icons.circle_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final list = widget.entries;
    final shown = _all || list.length <= workLogFolded ? list : list.take(workLogFolded).toList();
    return DrSection(
      key: const Key('dr-work-log'),
      title: 'Work log',
      count: list.length,
      info: lineInfo['workLog'],
      children: [
        if (list.isEmpty) Text('Nothing recorded in Maleva today', style: TextStyle(color: mc.muted)),
        for (final e in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 44,
                child: Text(workLogTime(e.time),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: mc.muted)),
              ),
              Icon(_icon(e.kind), size: 14, color: mc.muted),
              const SizedBox(width: 4),
              SizedBox(
                width: 70,
                child: Text(workLogKindLabel(e.kind), style: TextStyle(fontSize: 12, color: mc.muted)),
              ),
              Expanded(child: Text(e.text, style: const TextStyle(fontSize: 13))),
              if (e.jobNo != null && e.jobNo!.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(e.jobNo!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        if (list.length > workLogFolded)
          TextButton(
            key: const Key('dr-work-log-all'),
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show less' : 'Show all ${list.length}'),
          ),
      ],
    );
  }
}
