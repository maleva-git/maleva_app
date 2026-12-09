import 'package:flutter/material.dart';
import 'package:maleva/core/ui/premium.dart';

import 'cs_board_logic.dart';
import 'cs_board_models.dart';

/// One job (or enquiry) on the phone board: the short set of columns the team fills (design §4.4) in a compact card.
class CsRowCard extends StatelessWidget {
  const CsRowCard({
    super.key,
    required this.row,
    required this.today,
    required this.fields,
    required this.v2Ready,
    this.showOwner = false,
    this.onTap,
  });

  final CsRow row;
  final String today;

  /// The extra fields to show (already the open view's choice).
  final List<CsField> fields;
  final bool v2Ready;

  /// Team / Everyone boards: whose job it is.
  final bool showOwner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mark = csHexColor(row.color);
    final due = v2Ready && isFollowUpDue(row.followUpDate, today);
    // the team Excel's order (owner 2026-11-28): ETA, ETB, vessel, ETD / collection, AWB, truck / port, cargo /
    // customer, job type. An off-land job shows the off vessel and its times, marked OFF.
    final vesselLine = csVesselLine(row);
    final collectLine = csCollectLine(row);
    final portCargoLine = csPortCargoLine(row);
    final extras = [
      for (final f in fields)
        if (f.appliesTo(row) && extraDisplay(f, row.extra['${f.id}']).isNotEmpty)
          (f.name, extraDisplay(f, row.extra['${f.id}'])),
    ];
    return Card(
      key: ValueKey('cs-card-${row.kind}-${row.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Px.line)),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 5, color: mark ?? Colors.transparent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        row.isEnquiry ? 'No job yet' : row.jobNo,
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14, color: row.isEnquiry ? Px.orange : Px.ink),
                      ),
                    ),
                    if (row.vesselSoon)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Tooltip(
                            message: 'Vessel berths within 24 hours',
                            child: Icon(Icons.anchor, size: 15, color: Px.red)),
                      ),
                    if (!row.isEnquiry && row.status != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: _Chip(row.status!, csStatusToneOf(row.status)),
                      ),
                    if (v2Ready && row.group != null) _Chip(row.group!, csGroupTone),
                  ]),
                  if (vesselLine.isNotEmpty) _Line(Icons.directions_boat_outlined, vesselLine),
                  if (collectLine.isNotEmpty) _Line(Icons.local_shipping_outlined, collectLine),
                  if (portCargoLine.isNotEmpty) _Line(Icons.inventory_2_outlined, portCargoLine),
                  if (row.customer != null || row.jobType != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                          [if (row.customer != null) row.customer!, if (row.jobType != null) row.jobType!].join('  ·  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, color: Px.ink, fontSize: 13)),
                    ),
                  if (row.deliveryDate != null)
                    _Line(Icons.flag_outlined, 'Deliver ${csShortDateTime(row.deliveryDate)}'),
                  if (row.remarks1 != null) _Line(Icons.tag, 'Ref ${row.remarks1}'),
                  if (showOwner && row.owner != null) _Line(Icons.person_outline, row.owner!),
                  if (v2Ready && (row.nextStep != null || row.followUpDate != null))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        [
                          if (row.nextStep != null) row.nextStep!,
                          if (row.followUpDate != null)
                            isFollowUpOverdue(row.followUpDate, today)
                                ? '(overdue ${csShortDay(row.followUpDate)})'
                                : due
                                    ? '(follow up today)'
                                    : '(${csShortDay(row.followUpDate)})',
                        ].join(' '),
                        key: ValueKey('cs-next-${row.id}'),
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: due ? FontWeight.w700 : FontWeight.w500,
                            color: due ? Px.red : Px.blue),
                      ),
                    ),
                  if (extras.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(spacing: 8, runSpacing: 2, children: [
                        for (final (name, value) in extras)
                          Text('$name: $value', style: const TextStyle(fontSize: 11.5, color: Px.sub)),
                      ]),
                    ),
                  if (row.markLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(row.markLabel!,
                          style: const TextStyle(fontSize: 11.5, color: Px.sub, fontStyle: FontStyle.italic)),
                    ),
                  if (!row.isEnquiry)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        for (final (_, label, done) in stepsOf(row))
                          Padding(padding: const EdgeInsets.only(right: 6), child: _Tick(label, done)),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 14, color: Px.muted),
          const SizedBox(width: 4),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12, color: Px.sub))),
        ]),
      );
}

class _Tick extends StatelessWidget {
  const _Tick(this.label, this.done);
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: done ? Px.greenSoft : Colors.transparent,
          border: Border.all(color: done ? const Color(0xFFA7F3D0) : Px.line),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (done) const Icon(Icons.check, size: 11, color: Px.green),
          Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: done ? Px.green : Px.muted)),
        ]),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.tone);
  final String text;
  final CsTone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: tone.foreground)),
      );
}

/// A coloured section line like the Excel's, with its count; a tap folds it.
class CsSectionHeader extends StatelessWidget {
  const CsSectionHeader({super.key, required this.section, required this.folded, required this.onTap});
  final CsSection section;
  final bool folded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Material(
          color: section.tone.background,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: ValueKey('cs-section-${section.key}'),
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                Icon(folded ? Icons.chevron_right : Icons.expand_more, size: 18, color: section.tone.foreground),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(section.label.toUpperCase(),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          letterSpacing: 0.3,
                          color: section.tone.foreground)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(10)),
                  child: Text('${section.rows.length}',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: section.tone.foreground)),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// The to-do lines (payments to chase, refunds, follow-ups) at the top of My jobs; read-only on a colleague's.
class CsTodoSection extends StatefulWidget {
  const CsTodoSection({
    super.key,
    required this.todos,
    required this.editable,
    required this.today,
    required this.onAdd,
    required this.onDone,
    required this.onDue,
    required this.onGroup,
    required this.onDelete,
  });

  final List<CsTodo> todos;
  final bool editable;
  final String today;
  final Future<bool> Function(String text) onAdd;
  final void Function(CsTodo todo, bool done) onDone;
  final void Function(CsTodo todo) onDue;
  final void Function(CsTodo todo) onGroup;
  final void Function(CsTodo todo) onDelete;

  @override
  State<CsTodoSection> createState() => _CsTodoSectionState();
}

class _CsTodoSectionState extends State<CsTodoSection> {
  final _text = TextEditingController();
  bool _folded = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    if (await widget.onAdd(text)) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.todos.where((t) => !t.done).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFFDE68A))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            key: const ValueKey('cs-todo-header'),
            onTap: () => setState(() => _folded = !_folded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: const Color(0xFFFFFBEB),
              child: Row(children: [
                Icon(_folded ? Icons.chevron_right : Icons.expand_more, size: 18, color: const Color(0xFF92400E)),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text('TO-DO',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF92400E))),
                ),
                Text('$open', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
              ]),
            ),
          ),
          if (!_folded) ...[
            for (final t in sortTodos(widget.todos))
              ListTile(
                key: ValueKey('cs-todo-${t.id}'),
                dense: true,
                contentPadding: const EdgeInsets.only(left: 4, right: 4),
                leading: Checkbox(
                  value: t.done,
                  onChanged: widget.editable ? (v) => widget.onDone(t, v ?? false) : null,
                ),
                title: Text(t.text,
                    style: TextStyle(
                        decoration: t.done ? TextDecoration.lineThrough : null, color: t.done ? Px.muted : Px.ink)),
                subtitle: (t.dueDate != null || t.group != null)
                    ? Text(
                        [
                          if (t.dueDate != null) 'Due ${csShortDay(t.dueDate)}',
                          if (t.group != null) t.group!,
                        ].join(' · '),
                        style: TextStyle(
                            color: !t.done && isFollowUpDue(t.dueDate, widget.today) ? Px.red : Px.sub,
                            fontWeight: !t.done && isFollowUpDue(t.dueDate, widget.today) ? FontWeight.w700 : null),
                      )
                    : null,
                trailing: widget.editable
                    ? PopupMenuButton<String>(
                        key: ValueKey('cs-todo-menu-${t.id}'),
                        onSelected: (v) => switch (v) {
                          'due' => widget.onDue(t),
                          'group' => widget.onGroup(t),
                          _ => widget.onDelete(t),
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'due', child: Text('Due date')),
                          PopupMenuItem(value: 'group', child: Text('Group')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      )
                    : null,
              ),
            if (widget.todos.isEmpty && !widget.editable)
              const Padding(padding: EdgeInsets.all(12), child: Text('No to-dos', style: TextStyle(color: Px.sub))),
            if (widget.editable)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 4, 8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('cs-todo-new'),
                      controller: _text,
                      maxLength: 500,
                      decoration: const InputDecoration(
                          hintText: 'Add a to-do (DHL refund, SOA follow-up)', isDense: true, counterText: ''),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  IconButton(
                      key: const ValueKey('cs-todo-add'),
                      icon: const Icon(Icons.add_circle, color: Px.blue),
                      onPressed: _add),
                ]),
              ),
          ],
        ]),
      ),
    );
  }
}
