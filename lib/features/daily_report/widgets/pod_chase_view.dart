import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';

/// Upload a proof for a row (the member's own editable report only): Take photo (camera) or Upload (gallery).
class PodEditing {
  const PodEditing({required this.onProof, this.busy = false});
  final void Function(DrPodRow row, ImageSource source) onProof;
  final bool busy;
}

/// The POD chase (today only): jobs moved to WAITING FOR POD today with the proof of the day (they block Submit
/// until proved), then the jobs waiting from earlier days. Read-only for the leader.
class DrPodChaseView extends StatelessWidget {
  const DrPodChaseView({super.key, required this.chase, this.editing});
  final DrPodChase chase;
  final PodEditing? editing;

  @override
  Widget build(BuildContext context) {
    final today = chase.jobs.where((r) => r.needsProof).toList();
    final earlier = chase.jobs.where((r) => !r.needsProof).toList();
    final moved = podMovedToday(chase);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(),
      Row(children: [
        Expanded(
          child: Text.rich(TextSpan(children: [
            const TextSpan(text: 'POD proof (moved today): ', style: TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(
                text: moved == 0 ? '0' : '${chase.asked} of $moved given',
                style: TextStyle(fontWeight: FontWeight.w800, color: moved == 0 ? context.mc.faint : null)),
          ])),
        ),
        DrInfoTip(lineInfo['podChase']!),
      ]),
      if (!chase.ready && chase.note != null) DrNotice(chase.note!),
      if (chase.ready && !chase.mailComplete && chase.mailNote != null && today.isNotEmpty) DrNotice(chase.mailNote!),
      for (final row in today) _PodRowCard(row: row, editing: chase.ready ? editing : null),
      if (earlier.isNotEmpty) _EarlierList(rows: earlier),
    ]);
  }
}

class _PodRowCard extends StatelessWidget {
  const _PodRowCard({required this.row, this.editing});
  final DrPodRow row;
  final PodEditing? editing;

  @override
  Widget build(BuildContext context) {
    final proved = row.proof != null;
    final tone = proved ? StatusTone.success : StatusTone.danger;
    final sub = [row.vessel, row.customer, if (row.movedAt != null) 'moved ${timeOf(row.movedAt)}']
        .whereType<String>()
        .join(' · ');
    final edit = editing;
    return Container(
      key: ValueKey('pod-row-${row.saleOrderId}'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(border: Border.all(color: context.mc.outline), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(row.jobNo, style: const TextStyle(fontWeight: FontWeight.w700)),
        if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12, color: context.mc.muted)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: context.mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
            child: Text(proofLabel(row),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.mc.toneFg(tone))),
          ),
          if (row.overdue)
            Text(overdueLabel(row), style: TextStyle(fontSize: 12, color: context.mc.toneFg(StatusTone.warning))),
        ]),
        for (final p in row.proofs)
          Text(
              '${p.kind == 'POD' ? 'POD' : p.kind == 'PICTURE' ? 'Picture' : 'Mail'} ${timeOf(p.at)}'
              '${p.employeeName != null ? ' · ${p.employeeName}' : ''}',
              style: TextStyle(fontSize: 12, color: context.mc.muted)),
        if (edit != null)
          Wrap(children: [
            TextButton.icon(
              onPressed: edit.busy ? null : () => edit.onProof(row, ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Take photo'),
            ),
            TextButton.icon(
              onPressed: edit.busy ? null : () => edit.onProof(row, ImageSource.gallery),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Upload'),
            ),
          ]),
      ]),
    );
  }
}

class _EarlierList extends StatefulWidget {
  const _EarlierList({required this.rows});
  final List<DrPodRow> rows;

  @override
  State<_EarlierList> createState() => _EarlierListState();
}

class _EarlierListState extends State<_EarlierList> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(_open ? Icons.expand_more : Icons.chevron_right, size: 18, color: context.mc.muted),
              Expanded(child: Text('Waiting for POD from earlier days: ${widget.rows.length}')),
              DrInfoTip(lineInfo['podEarlier']!),
            ]),
          ),
        ),
        if (_open)
          for (final r in widget.rows)
            Padding(
              padding: const EdgeInsets.only(left: 18, bottom: 4),
              child: Text(
                '${r.jobNo} · ${r.days == null ? '-' : '${r.days} ${r.days == 1 ? 'day' : 'days'}'}'
                '${r.overdue ? ' · ${overdueLabel(r)}' : ''}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
      ]);
}
