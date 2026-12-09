import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/rti/rti_api.dart';

import 'release_nos_cubit.dart';

/// The "Release no" tab (owner 2026-11-02): one card per FW job number with its jobs below — the release no given, or a
/// box to type it and Save. Pending = still to give (the to-do list), Given = all in. The agent sees his own stops only.
class ReleaseNosTab extends StatelessWidget {
  const ReleaseNosTab({super.key, this.api});

  final RtiApi? api;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ReleaseNosCubit>(
      create: (_) => ReleaseNosCubit(api ?? GetIt.instance<RtiApi>())..load(),
      child: const _ReleaseNosView(),
    );
  }
}

/// The same screen on its own page (side menu for people whose dashboard has no tab).
class ReleaseNosPage extends StatelessWidget {
  const ReleaseNosPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Release no')), body: const ReleaseNosTab());
}

const String releaseNosPath = '/release_nos';

final _ddmm = DateFormat('dd/MM/yyyy');

String _dayText(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? '' : DateFormat('dd/MM').format(d);
}

String _stopText(String? activity) {
  final a = (activity ?? '').trim().toUpperCase();
  if (a == 'BREAK_SEAL') return 'Break seal';
  if (a == 'SEAL') return 'Seal';
  if (a.contains('SEAL') && a.contains('BREAK')) return 'Seal and break';
  return (activity ?? '').trim();
}

class _ReleaseNosView extends StatelessWidget {
  const _ReleaseNosView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReleaseNosCubit, ReleaseNosState>(
      builder: (context, state) {
        final cubit = context.read<ReleaseNosCubit>();
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            children: [
              _Header(state: state),
              const SizedBox(height: 10),
              if (state.error != null)
                _Message(text: state.error!, color: Colors.red.shade700, onRetry: cubit.load)
              else if (state.loading && state.cards.isEmpty)
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
              else if (state.search.trim().isNotEmpty && state.visibleCards.isEmpty)
                _FindSmk(state: state)
              else if (state.cards.isEmpty)
                _Message(
                  text: state.tab == ReleaseNosFilter.pending
                      ? 'Nothing to give: every release no in these dates is in.'
                      : 'No FW job with all release nos given in these dates.',
                  color: Colors.black54,
                )
              else
                ...state.visibleCards.map((c) => _FwJobCard(card: c, state: state)),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final ReleaseNosState state;

  Future<void> _pick(BuildContext context, bool from) async {
    final cubit = context.read<ReleaseNosCubit>();
    final picked = await showDatePicker(
      context: context,
      initialDate: from ? state.from : state.to,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null) return;
    var a = from ? picked : state.from;
    var b = from ? state.to : picked;
    if (b.isBefore(a)) b = a;
    if (b.difference(a).inDays > 93) {
      from ? b = a.add(const Duration(days: 93)) : a = b.subtract(const Duration(days: 93));
    }
    await cubit.setRange(a, b);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReleaseNosCubit>();
    final left = state.pendingCount;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.black12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.confirmation_number_outlined, color: Color(0xFF1D4ED8)),
              const SizedBox(width: 8),
              const Expanded(child: Text('Release no', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: left == 0 ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(left == 0 ? 'All given' : '$left to give',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: left == 0 ? Colors.green.shade800 : Colors.orange.shade900)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<ReleaseNosFilter>(
            segments: const [
              ButtonSegment(value: ReleaseNosFilter.pending, label: Text('Pending'), icon: Icon(Icons.pending_actions, size: 18)),
              ButtonSegment(
                  value: ReleaseNosFilter.given, label: Text('Given'), icon: Icon(Icons.check_circle_outline, size: 18)),
            ],
            selected: {state.tab},
            onSelectionChanged: (s) => cubit.showTab(s.first),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _DateBox(label: 'From', day: state.from, onTap: () => _pick(context, true))),
              const SizedBox(width: 8),
              Expanded(child: _DateBox(label: 'To', day: state.to, onTap: () => _pick(context, false))),
            ],
          ),
          const SizedBox(height: 10),
          // owner 2026-11-30: find one SMK no (or job no) and type its release no
          TextField(
            key: const ValueKey('release-smk-search'),
            onChanged: cubit.setSearch,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              if (state.visibleCards.isEmpty) cubit.findSmk();
            },
            decoration: const InputDecoration(
              labelText: 'Search SMK no or job no',
              hintText: 'e.g. J25D11006879',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          if (state.search.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${state.visibleCards.fold<int>(0, (n, c) => n + c.rows.length)} found, pending and given',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
        ],
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.day, required this.onTap});

  final String label;
  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
        child: Row(children: [
          const Icon(Icons.calendar_month, size: 16),
          const SizedBox(width: 6),
          Text(_ddmm.format(day)),
        ]),
      ),
    );
  }
}

class _FwJobCard extends StatelessWidget {
  const _FwJobCard({required this.card, required this.state});

  final ReleaseNoCard card;
  final ReleaseNosState state;

  @override
  Widget build(BuildContext context) {
    final done = card.allGiven;
    final accent = done ? Colors.green.shade600 : Colors.orange.shade700;
    // Flutter draws rounded corners only on a one-colour border: the corners come from the clip, the coloured left edge
    // from the border (2026-11-30, the card threw while painting).
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
                left: BorderSide(color: accent, width: 4),
                top: const BorderSide(color: Colors.black12),
                right: const BorderSide(color: Colors.black12),
                bottom: const BorderSide(color: Colors.black12)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(card.fwJobNo ?? 'FW job ${card.fwJobId}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                  ),
                  Text('${card.given} of ${card.total}${done ? ' ✓' : ''}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: accent)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if ((card.truck ?? '').isNotEmpty) card.truck!,
                  if (!card.fromRti) 'no RTI',
                  if (_dayText(card.day).isNotEmpty) _dayText(card.day),
                ].join('  ·  '),
                style: const TextStyle(fontSize: 13, color: Colors.black87),
              ),
              Text(
                  '${_stopText(card.activityType)} at ${card.place ?? '?'}${(card.agentName ?? '').isNotEmpty ? '  ·  ${card.agentName}' : ''}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const Divider(height: 16),
              ...card.rows.map(
                  (r) => _RowLine(key: ValueKey('${releaseRowKey(card, r)}-${r.releaseNo}'), card: card, row: r, state: state)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowLine extends StatefulWidget {
  const _RowLine({super.key, required this.card, required this.row, required this.state});

  final ReleaseNoCard card;
  final ReleaseNoRow row;
  final ReleaseNosState state;

  @override
  State<_RowLine> createState() => _RowLineState();
}

class _RowLineState extends State<_RowLine> {
  late final TextEditingController _box = TextEditingController(text: widget.row.releaseNo ?? '');
  bool _editing = false;

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final label = widget.row.jobNo ?? '${widget.row.jobId}';
    try {
      await context.read<ReleaseNosCubit>().save(widget.card, widget.row, _box.text);
      messenger.showSnackBar(SnackBar(content: Text('Release no saved for $label')));
      if (mounted) setState(() => _editing = false);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiFailure ? e.message : 'Could not save the release no')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final saving = widget.state.savingKey == releaseRowKey(widget.card, row);
    final busy = widget.state.savingKey != null;
    // fw6 (owner 2026-11-11): the release no belongs to the SMK no — no box until the office types the SMK no
    final waiting = row.smkFirst && !row.given;
    final open = !waiting && (!row.given || _editing);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 6),
                child: Icon(row.given ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 17, color: row.given ? Colors.green : Colors.orange.shade700),
              ),
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: releaseNoRowLabel(row, widget.card.rows), style: const TextStyle(fontWeight: FontWeight.w600)),
                  // owner 2026-12-08: the SMK no next to the job no (the release no belongs to it)
                  const TextSpan(text: '  ·  ', style: TextStyle(color: Colors.black38)),
                  TextSpan(
                    text: releaseNoRowSmk(row),
                    style: (row.smkNo ?? '').trim().isEmpty
                        ? const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.black45)
                        : const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                  ),
                  if ((row.customer ?? '').isNotEmpty)
                    TextSpan(text: '\n${row.customer}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ])),
              ),
              if (row.given && !_editing)
                TextButton(
                  onPressed: busy ? null : () => setState(() => _editing = true),
                  child: Text(row.releaseNo!.trim(), style: TextStyle(fontWeight: FontWeight.w700, color: Colors.green.shade800)),
                ),
            ],
          ),
          if (waiting)
            const Padding(
              padding: EdgeInsets.only(left: 23, top: 4),
              child: Text(smkFirstText, style: TextStyle(fontSize: 13, color: Colors.deepOrange, fontWeight: FontWeight.w600)),
            ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(left: 23, top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _box,
                      decoration: const InputDecoration(labelText: 'Release no', isDense: true, border: OutlineInputBorder()),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: busy ? null : _save,
                    child: saving
                        ? const SizedBox(
                            width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Save'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Owner 2026-11-30: the SMK no is not in the agent's list for these dates — look it up on the server (any date) and
/// give its release no there (saved by SMK no, as the Exit Update screen).
class _FindSmk extends StatefulWidget {
  const _FindSmk({required this.state});

  final ReleaseNosState state;

  @override
  State<_FindSmk> createState() => _FindSmkState();
}

class _FindSmkState extends State<_FindSmk> {
  final TextEditingController _box = TextEditingController();

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final smk = widget.state.found?.smkNo ?? '';
    try {
      await context.read<ReleaseNosCubit>().saveFound(_box.text);
      _box.clear();
      messenger.showSnackBar(SnackBar(content: Text('Release no saved for SMK $smk')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiFailure ? e.message : 'Could not save the release no')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cubit = context.read<ReleaseNosCubit>();
    final found = state.found;
    final saving = found != null && state.savingKey == 'smk-${found.smkNo}';
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.black12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('"${state.search.trim()}" is not in your list from ${_ddmm.format(state.from)} to ${_ddmm.format(state.to)}.',
              style: const TextStyle(color: Colors.black87)),
          const SizedBox(height: 8),
          if (found == null)
            FilledButton.icon(
              key: const ValueKey('release-smk-find'),
              onPressed: state.finding ? null : cubit.findSmk,
              icon: state.finding
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.travel_explore),
              label: const Text('Find this SMK no'),
            ),
          if (state.findError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(state.findError!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
            ),
          if (found != null) ...[
            const Divider(height: 18),
            Text('SMK ${found.smkNo}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            Text(
              [
                found.jobNo ?? 'Job ${found.jobId}',
                if ((found.formType ?? '').isNotEmpty) found.formType!,
                'leg ${found.leg}',
              ].join('  ·  '),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if ((found.customer ?? '').isNotEmpty)
              Text(found.customer!, style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 6),
            Text(
              (found.releaseNo ?? '').trim().isEmpty ? 'Release no not given yet' : 'Release no: ${found.releaseNo!.trim()}',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: (found.releaseNo ?? '').trim().isEmpty ? Colors.orange.shade800 : Colors.green.shade800),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('release-smk-box'),
                    controller: _box,
                    decoration: InputDecoration(
                      labelText: (found.releaseNo ?? '').trim().isEmpty ? 'Release no' : 'Change release no',
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('release-smk-save'),
                  onPressed: state.savingKey != null ? null : _save,
                  child: saving
                      ? const SizedBox(
                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.color, this.onRetry});

  final String text;
  final Color color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
      child: Column(children: [
        Text(text, textAlign: TextAlign.center, style: TextStyle(color: color)),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Try again')),
      ]),
    );
  }
}
