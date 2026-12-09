import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';

/// 7. Follow-up: yesterday's items with a Done / Not done tick (not-done items can be carried over), and today's
/// "Follow-up for tomorrow" list (one line each).
class DrFollowUpSection extends StatefulWidget {
  const DrFollowUpSection(
      {super.key, required this.yesterday, required this.draft, required this.editable, required this.onChange});
  final List<DrFollowUpItem> yesterday;
  final ReportDraft draft;
  final bool editable;
  final ValueChanged<ReportDraft> onChange;

  @override
  State<DrFollowUpSection> createState() => _DrFollowUpSectionState();
}

class _DrFollowUpSectionState extends State<DrFollowUpSection> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    final next = withFollowUp(widget.draft, _text.text);
    if (identical(next, widget.draft)) return;
    widget.onChange(next);
    _text.clear();
  }

  Widget _choice(String label, bool active, StatusTone tone, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 12)),
          selected: active,
          selectedColor: context.mc.toneBg(tone),
          onSelected: onTap == null ? null : (_) => onTap(),
          visualDensity: VisualDensity.compact,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final items = d.followUpItems;
    final muted = TextStyle(fontSize: 12, color: context.mc.muted, fontWeight: FontWeight.w600);
    return DrSection(title: 'Follow-up', count: items.length, info: lineInfo['followUp'], children: [
      if (widget.yesterday.isNotEmpty) ...[
        Text("Yesterday's follow-up · ${yesterdaySummary(widget.yesterday, d.yesterdayDone)}", style: muted),
        for (final item in widget.yesterday)
          Padding(
            key: ValueKey('yesterday-${item.key}'),
            padding: const EdgeInsets.only(top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(followUpLabel(item)),
              Wrap(children: [
                _choice(
                    'Done',
                    d.yesterdayDone[item.key] == true,
                    StatusTone.success,
                    widget.editable
                        ? () => widget.onChange(d.copyWith(yesterdayDone: {...d.yesterdayDone, item.key: true}))
                        : null),
                _choice(
                    'Not done',
                    d.yesterdayDone[item.key] == false,
                    StatusTone.danger,
                    widget.editable
                        ? () => widget.onChange(d.copyWith(yesterdayDone: {...d.yesterdayDone, item.key: false}))
                        : null),
                if (widget.editable && d.yesterdayDone[item.key] == false)
                  TextButton(onPressed: () => widget.onChange(carryOver(d, item)), child: const Text('Carry over')),
              ]),
            ]),
          ),
        const SizedBox(height: 8),
      ],
      Text('Follow-up for tomorrow', style: muted),
      if (items.isEmpty) Text('NIL', style: TextStyle(color: context.mc.faint)),
      for (final item in items)
        Row(key: ValueKey('follow-up-${item.key}'), children: [
          const Text('• '),
          Expanded(child: Text(followUpLabel(item))),
          if (widget.editable)
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () =>
                  widget.onChange(d.copyWith(followUpItems: items.where((i) => i.key != item.key).toList())),
            ),
        ]),
      if (widget.editable && items.length < followUpItemsMax)
        Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('follow-up-input'),
              controller: _text,
              maxLength: followUpItemMax,
              decoration:
                  const InputDecoration(hintText: 'e.g. Chase FUJI for landing note', counterText: '', isDense: true),
              onSubmitted: (_) => _add(),
            ),
          ),
          TextButton(onPressed: _add, child: const Text('Add')),
        ]),
    ]);
  }
}

/// 8. Other notes (optional; owner 2026-11-18, was "Remarks"; "NIL" when empty).
class DrRemarksBox extends StatefulWidget {
  const DrRemarksBox({super.key, required this.value, required this.editable, required this.onChange});
  final String value;
  final bool editable;
  final ValueChanged<String> onChange;

  @override
  State<DrRemarksBox> createState() => _DrRemarksBoxState();
}

class _DrRemarksBoxState extends State<DrRemarksBox> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(DrRemarksBox old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DrSection(title: 'Other notes (optional)', children: [
        if (widget.editable)
          TextField(
            key: const ValueKey('remarks-input'),
            controller: _text,
            maxLength: remarksMax,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(hintText: 'NIL', border: OutlineInputBorder(), isDense: true),
            onChanged: widget.onChange,
          )
        else
          Text(widget.value.trim().isEmpty ? 'NIL' : widget.value),
      ]);
}

/// Summary of the day (owner 2026-11-29): the member's own few lines about the day, optional.
class DrDaySummaryBox extends StatefulWidget {
  const DrDaySummaryBox({super.key, required this.value, required this.editable, required this.onChange});
  final String value;
  final bool editable;
  final ValueChanged<String> onChange;

  @override
  State<DrDaySummaryBox> createState() => _DrDaySummaryBoxState();
}

class _DrDaySummaryBoxState extends State<DrDaySummaryBox> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(DrDaySummaryBox old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DrSection(title: 'Summary of the day (optional)', children: [
        if (widget.editable)
          TextField(
            key: const ValueKey('day-summary-input'),
            controller: _text,
            maxLength: summaryMax,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
                hintText: 'Your day in a few lines: what went well, what is still open',
                border: OutlineInputBorder(),
                isDense: true),
            onChanged: widget.onChange,
          )
        else
          Text(widget.value.trim().isEmpty ? '-' : widget.value),
      ]);
}
