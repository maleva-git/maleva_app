import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';

/// Small building blocks shared by the daily report screens.

StatusTone toneOf(String status) => switch (status) {
      'SEEN' => StatusTone.success,
      'SUBMITTED' => StatusTone.info,
      'LATE' => StatusTone.warning,
      'MISSING' => StatusTone.danger,
      // approved HR leave: calm, never red (owner 2026-11-18)
      'ON_LEAVE' => StatusTone.info,
      _ => StatusTone.neutral,
    };

/// The leader's rating (owner 2026-11-18): "Good" green, "OK" grey, "Needs work" amber; [long] = "Leader's rating: Good".
class DrRatingChip extends StatelessWidget {
  const DrRatingChip(this.rating, {super.key, this.long = false});
  final String rating;
  final bool long;

  @override
  Widget build(BuildContext context) {
    final tone = ratingTone(rating);
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
      child: Text(long ? "Leader's rating: ${ratingLabel(rating)}" : ratingLabel(rating),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: mc.toneFg(tone))),
    );
  }
}

/// A coloured chip with the status word: Draft, Submitted, Seen, Late, Missing, On leave.
class DrStatusChip extends StatelessWidget {
  const DrStatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final tone = toneOf(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: context.mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
      child: Text(statusLabel[status] ?? status,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.mc.toneFg(tone))),
    );
  }
}

/// The (i): one sentence on how a line is counted, in a dialog.
class DrInfoTip extends StatelessWidget {
  const DrInfoTip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => InkWell(
        customBorder: const CircleBorder(),
        onTap: () => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            content: Text(text),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(Icons.info_outline, size: 16, color: context.mc.faint),
        ),
      );
}

/// A card with a title (and an optional count and (i)) around one report section.
class DrSection extends StatelessWidget {
  const DrSection({super.key, required this.title, this.count, this.info, required this.children});
  final String title;
  final int? count;
  final String? info;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.mc.outline)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Flexible(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text('($count)', style: TextStyle(color: context.mc.muted, fontWeight: FontWeight.w600)),
                ],
                if (info != null) DrInfoTip(info!),
              ]),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      );
}

/// Owner 2026-11-18: lines whose value is 0 are hidden unless the reader taps "Show all lines". Without a scope every
/// line shows.
class DrLinesScope extends InheritedWidget {
  const DrLinesScope({super.key, required this.showAll, required super.child});
  final bool showAll;

  /// True when a line with [value] should be hidden here.
  static bool hides(BuildContext context, String value) {
    final scope = context.dependOnInheritedWidgetOfExactType<DrLinesScope>();
    return scope != null && !scope.showAll && value.trim() == '0';
  }

  @override
  bool updateShouldNotify(DrLinesScope oldWidget) => oldWidget.showAll != showAll;
}

/// Add / remove jobs by hand on a line (only while the member can still edit the report).
class LineEditing {
  const LineEditing({required this.onAdd, required this.onRemove, this.busy = false});
  final VoidCallback onAdd;
  final void Function(int saleOrderId) onRemove;
  final bool busy;
}

/// One line of the report ("Jobs created: 3"); tapping it opens the jobs behind the number.
class DrFigureLine extends StatefulWidget {
  const DrFigureLine(
      {super.key, required this.label, required this.value, required this.jobs, this.info, this.editing});
  final String label;
  final String value;
  final List<DrJob> jobs;
  final String? info;
  final LineEditing? editing;

  @override
  State<DrFigureLine> createState() => _DrFigureLineState();
}

class _DrFigureLineState extends State<DrFigureLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (DrLinesScope.hides(context, widget.value)) return const SizedBox.shrink();
    final empty = widget.jobs.isEmpty;
    final canOpen = !empty || widget.editing != null;
    final edit = widget.editing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: canOpen ? () => setState(() => _open = !_open) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Icon(_open ? Icons.expand_more : Icons.chevron_right,
                  size: 18, color: canOpen ? context.mc.muted : Colors.transparent),
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${widget.label}: '),
                  TextSpan(
                      text: widget.value,
                      style: TextStyle(
                          fontWeight: empty ? FontWeight.w600 : FontWeight.w800,
                          color: empty ? context.mc.faint : null)),
                ])),
              ),
              if (widget.info != null) DrInfoTip(widget.info!),
            ]),
          ),
        ),
        if (_open && canOpen)
          Padding(
            padding: const EdgeInsets.only(left: 18, bottom: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final job in widget.jobs)
                DrJobRow(
                    job: job,
                    onRemove: edit != null && !edit.busy && job.added ? () => edit.onRemove(job.saleOrderId) : null),
              if (edit != null)
                TextButton.icon(
                  onPressed: edit.busy ? null : edit.onAdd,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add a job'),
                ),
            ]),
          ),
      ],
    );
  }
}

/// One job: number, vessel, status and its note; "added by me" with a remove button while editing.
class DrJobRow extends StatelessWidget {
  const DrJobRow({super.key, required this.job, this.onRemove});
  final DrJob job;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final sub = [job.vessel, job.port, job.status].whereType<String>().join(' · ');
    // Tomorrow's jobs (owner 2026-11-18): no truck in Planning = red, truck planned = green.
    final tone = switch (job.state) {
      'NO_TRUCK' => StatusTone.danger,
      'PLANNED' => StatusTone.success,
      _ => null,
    };
    var note = jobNote(job);
    if (job.state == 'NO_TRUCK' && !note.toLowerCase().contains('no truck')) {
      note = note == '-' ? 'No truck in Planning yet' : '$note · No truck in Planning yet';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: context.mc.surface2, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(job.jobNo.isEmpty ? '${job.saleOrderId}' : job.jobNo,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              if (job.added) ...[
                const SizedBox(width: 6),
                Text('added by me', style: TextStyle(fontSize: 11, color: context.mc.leavePending)),
              ],
            ]),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12, color: context.mc.muted)),
            Text(note,
                style: TextStyle(
                    fontSize: 12,
                    // Done by a colleague (owner 2026-11-18): grey, not counted for the member.
                    color: job.state == 'DONE_OTHER'
                        ? context.mc.faint
                        : tone == null
                            ? context.mc.muted
                            : context.mc.toneFg(tone),
                    fontWeight: tone == StatusTone.danger ? FontWeight.w700 : null)),
          ]),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Remove ${job.jobNo}',
            icon: const Icon(Icons.close, size: 18),
            onPressed: onRemove,
          ),
      ]),
    );
  }
}

/// One Mail line; tapping it opens the mails behind the number (domain and subject only).
class DrMailLine extends StatefulWidget {
  const DrMailLine(
      {super.key,
      required this.label,
      required this.value,
      required this.mails,
      required this.info,
      this.note,
      this.statusRows = false});
  final String label;

  /// Show each mail as a [DrMailStatusRow] (customer name + status chip) instead of the reply detail.
  final bool statusRows;

  /// The same note for every mail (instead of the reply detail), e.g. the colleague list.
  final String? note;
  final String value;
  final List<DrMail> mails;
  final String info;

  @override
  State<DrMailLine> createState() => _DrMailLineState();
}

class _DrMailLineState extends State<DrMailLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (DrLinesScope.hides(context, widget.value)) return const SizedBox.shrink();
    final empty = widget.mails.isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: empty ? null : () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Icon(_open ? Icons.expand_more : Icons.chevron_right,
                size: 18, color: empty ? Colors.transparent : context.mc.muted),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${widget.label}: '),
                TextSpan(
                    text: widget.value,
                    style: TextStyle(
                        fontWeight: empty ? FontWeight.w600 : FontWeight.w800, color: empty ? context.mc.faint : null)),
              ])),
            ),
            DrInfoTip(widget.info),
          ]),
        ),
      ),
      if (_open && !empty)
        Padding(
          padding: const EdgeInsets.only(left: 18, bottom: 6),
          child: Column(children: [
            for (final m in widget.mails) widget.statusRows ? DrMailStatusRow(m) : _mailRow(context, m),
          ]),
        ),
    ]);
  }

  Widget _mailRow(BuildContext context, DrMail m) {
    final detail = [
      if (m.receivedAt != null) 'In ${timeOf(m.receivedAt)}',
      if (m.state == 'REPLIED') 'Replied ${timeOf(m.repliedAt)}${m.minutes != null ? ' (${m.minutes} min)' : ''}',
      if (m.state == 'WAITING') 'Waiting',
      if (m.onTime == true) 'on time',
      if (m.onTime == false) 'late',
      if (m.phrase != null) '"${m.phrase}"',
      if (m.hoursSince != null) '${m.hoursSince} h since',
    ].join(' · ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: context.mc.surface2, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ...drMailSender(context, m),
        if ((m.handledBy != null ? drHandledText(m) : widget.note ?? detail).isNotEmpty)
          Text(m.handledBy != null ? drHandledText(m) : widget.note ?? detail,
              style: TextStyle(fontSize: 12, color: context.mc.muted)),
      ]),
    );
  }
}

/// One mail that needed the member's reply, with its status chip (owner 2026-11-18: each mail once).
class DrMailStatusRow extends StatelessWidget {
  const DrMailStatusRow(this.mail, {super.key});
  final DrMail mail;

  @override
  Widget build(BuildContext context) {
    final (text, tone) = drMailStatus(mail);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: context.mc.surface2, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ...drMailSender(context, mail, trailing: timeOf(mail.receivedAt)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: context.mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
          child:
              Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.mc.toneFg(tone))),
        ),
      ]),
    );
  }
}

/// The sender of a mail (owner 2026-11-18): the customer name in bold above the domain when Maleva knows it; the subject
/// only when it has text.
List<Widget> drMailSender(BuildContext context, DrMail m, {String? trailing}) {
  final subject = m.subject?.trim() ?? '';
  final customer = m.customer?.trim() ?? '';
  final domain = m.domain ?? '-';
  final top = customer.isNotEmpty ? customer : domain;
  return [
    Row(children: [
      Expanded(child: Text(top, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
      if (trailing != null && trailing.isNotEmpty)
        Text(trailing, style: TextStyle(fontSize: 12, color: context.mc.muted)),
    ]),
    if (customer.isNotEmpty) Text(domain, style: TextStyle(fontSize: 12, color: context.mc.muted)),
    if (subject.isNotEmpty) Text(subject, style: const TextStyle(fontSize: 12)),
  ];
}

/// A short red or grey message under the buttons.
class DrNotice extends StatelessWidget {
  const DrNotice(this.text, {super.key, this.tone = StatusTone.warning});
  final String text;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: context.mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(color: context.mc.toneFg(tone), fontSize: 13)),
      );
}

/// The Mail count table (owner 2026-11-18): every kind of mail with its number, indented under its group.
class DrMailCountTable extends StatelessWidget {
  const DrMailCountTable(this.rows, {super.key});
  final List<DrMailCount> rows;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Container(
      key: const Key('dr-mail-counts'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(border: Border.all(color: mc.outline), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          decoration:
              BoxDecoration(color: mc.surface2, borderRadius: const BorderRadius.vertical(top: Radius.circular(10))),
          child: Row(children: [
            Expanded(
                child: Text('MAILS TODAY',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: mc.muted))),
            DrInfoTip(lineInfo['mailTotal']!),
          ]),
        ),
        for (final r in rows)
          Padding(
            key: ValueKey('dr-count-${r.key}'),
            padding: EdgeInsets.fromLTRB(10.0 + r.level * 14, 5, 10, 5),
            child: Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: r.label,
                      style: TextStyle(
                          fontWeight: r.level == 0 ? FontWeight.w800 : (r.level == 1 ? FontWeight.w600 : null))),
                  if (r.note != null) TextSpan(text: ' · ${r.note}', style: TextStyle(fontSize: 12, color: mc.muted)),
                ])),
              ),
              Text('${r.value}',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: r.alert ? context.mc.toneFg(StatusTone.danger) : null)),
            ]),
          ),
      ]),
    );
  }
}
