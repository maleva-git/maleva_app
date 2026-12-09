import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../daily_report_logic.dart';
import '../daily_report_models.dart';
import 'daily_report_parts.dart';

/// "Today in short" (owner 2026-11-18): the server's one plain sentence of the day, at the top of the report.
class DrWorkSummary extends StatelessWidget {
  const DrWorkSummary(this.text, {super.key});
  final String? text;

  @override
  Widget build(BuildContext context) {
    final t = text?.trim() ?? '';
    if (t.isEmpty) return const SizedBox.shrink();
    final mc = context.mc;
    return Container(
      key: const Key('dr-work-summary'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: mc.toneBg(StatusTone.info), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Today in short',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mc.toneFg(StatusTone.info))),
        const SizedBox(height: 4),
        Text(t),
      ]),
    );
  }
}

/// The leader answers one problem; true when the reply was saved.
typedef DrProblemReply = Future<bool> Function(String key, String reply);

/// Maleva's drivers / trucks whose name contains [q] (`GET /api/daily-reports/problem-pick`).
typedef DrPickSearch = Future<List<DrPick>> Function(String kind, String q);

/// Problems faced today (owner 2026-11-18): the member writes what got in the way or ticks "No problems today"
/// ([editable]); everyone else reads it, and the member's leader ([onReply]) answers each problem.
class DrProblemsSection extends StatefulWidget {
  const DrProblemsSection({
    super.key,
    required this.draft,
    required this.editable,
    required this.onChange,
    this.pickJob,
    this.pickRef,
    this.onReply,
  });

  final ReportDraft draft;
  final bool editable;
  final ValueChanged<ReportDraft> onChange;

  /// "Pick a job" in the add form (the add-job search); null = no job picker.
  final Future<DrJob?> Function()? pickJob;

  /// The driver / truck list for "Who / what" when the kind is Driver or Truck; null = free text only.
  final DrPickSearch? pickRef;
  final DrProblemReply? onReply;

  @override
  State<DrProblemsSection> createState() => _DrProblemsSectionState();
}

class _DrProblemsSectionState extends State<DrProblemsSection> {
  bool _adding = false;
  String _kind = 'DRIVER';
  final _about = TextEditingController();
  final _text = TextEditingController();
  final _aboutFocus = FocusNode();
  DrJob? _job;
  String? _error;

  /// The picked driver / truck id (owner 2026-11-18); cleared when the text is changed by hand or the kind changes.
  int? _refId;
  List<DrPick> _picks = const [];
  bool _picking = false;
  Timer? _debounce;
  int _searchNo = 0;

  bool get _pickMode => widget.pickRef != null && problemKindPicks(_kind);

  @override
  void initState() {
    super.initState();
    _aboutFocus.addListener(_onAboutFocus);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _aboutFocus.dispose();
    _about.dispose();
    _text.dispose();
    super.dispose();
  }

  void _reset() {
    _debounce?.cancel();
    _about.clear();
    _text.clear();
    _job = null;
    _error = null;
    _kind = 'DRIVER';
    _refId = null;
    _picks = const [];
    _picking = false;
  }

  void _onAboutFocus() {
    if (_aboutFocus.hasFocus) {
      if (_pickMode && _refId == null) _search(now: true);
    } else {
      _debounce?.cancel();
      if (mounted) setState(() => _picks = const []);
    }
  }

  void _onAboutChanged(String _) {
    if (_refId != null) setState(() => _refId = null);
    if (_pickMode) _search();
  }

  /// Looks up the list after a short pause (at once on focus); an older answer never replaces a newer one.
  void _search({bool now = false}) {
    _debounce?.cancel();
    _debounce = Timer(now ? Duration.zero : const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      final no = ++_searchNo;
      final kind = _kind;
      setState(() => _picking = true);
      try {
        final found = await widget.pickRef!(kind, _about.text);
        if (!mounted || no != _searchNo) return;
        setState(() => _picks = _aboutFocus.hasFocus && problemKindPicks(_kind) ? found : const []);
      } catch (e, st) {
        AppLogger.instance.logError(e, st, 'Daily report problem pick');
        if (mounted && no == _searchNo) setState(() => _picks = const []);
      } finally {
        if (mounted && no == _searchNo) setState(() => _picking = false);
      }
    });
  }

  void _choose(DrPick p) {
    _debounce?.cancel();
    _searchNo++;
    _about.text = p.name;
    setState(() {
      _refId = p.id;
      _picks = const [];
      _picking = false;
    });
    _aboutFocus.unfocus();
  }

  void _setKind(String kind) {
    setState(() {
      // another list (or none): a picked id belongs to the old kind
      if (kind != _kind) _refId = null;
      _kind = kind;
      if (!_pickMode) {
        _debounce?.cancel();
        _picks = const [];
        _picking = false;
      }
    });
    if (_pickMode && _aboutFocus.hasFocus) _search(now: true);
  }

  void _add() {
    if (_text.text.trim().isEmpty) {
      setState(() => _error = 'Write what happened.');
      return;
    }
    final next = withProblem(widget.draft,
        kind: _kind,
        about: _about.text,
        refId: _refId,
        text: _text.text,
        saleOrderId: _job?.saleOrderId,
        jobNo: _job?.jobNo);
    if (identical(next, widget.draft)) return;
    widget.onChange(next);
    setState(() {
      _reset();
      _adding = false;
    });
  }

  Future<void> _pick() async {
    final job = await widget.pickJob?.call();
    if (job != null && mounted) setState(() => _job = job);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final mc = context.mc;
    final problems = d.problems;
    final none = d.noProblems && problems.isEmpty;
    return DrSection(title: 'Problems today', count: problems.isEmpty ? null : problems.length, children: [
      for (final p in problems)
        _DrProblemCard(
          key: ValueKey('problem-${p.key}'),
          problem: p,
          onRemove: widget.editable ? () => widget.onChange(withoutProblem(d, p.key)) : null,
          onReply: widget.onReply,
        ),
      if (!widget.editable && problems.isEmpty)
        Text(none ? 'No problems today' : 'Not answered',
            key: const Key('dr-problems-state'),
            style: TextStyle(fontWeight: FontWeight.w600, color: none ? mc.toneFg(StatusTone.success) : mc.faint)),
      if (widget.editable) ...[
        if (_adding)
          _form(context)
        else if (problems.length < problemsMax)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('dr-add-problem'),
              onPressed: () => setState(() => _adding = true),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add a problem'),
            ),
          ),
        CheckboxListTile(
          key: const Key('dr-no-problems'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('No problems today'),
          value: none,
          onChanged: problems.isNotEmpty ? null : (v) => widget.onChange(d.copyWith(noProblems: v ?? false)),
        ),
      ],
    ]);
  }

  Widget _form(BuildContext context) => Container(
        key: const Key('dr-problem-form'),
        margin: const EdgeInsets.only(top: 4, bottom: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: context.mc.surface2, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DropdownButtonFormField<String>(
            key: const Key('dr-problem-kind'),
            initialValue: _kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kind', isDense: true),
            items: [
              for (final e in problemKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => _setKind(v ?? 'OTHER'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('dr-problem-about'),
            controller: _about,
            focusNode: _aboutFocus,
            maxLength: problemAboutMax,
            onChanged: _onAboutChanged,
            decoration: InputDecoration(
                labelText: 'Who / what',
                hintText: _pickMode
                    ? (_kind == 'TRUCK' ? 'Search the truck list' : 'Search the driver list')
                    : 'e.g. driver ALI, truck WXY 1234',
                prefixIcon: _pickMode
                    ? Icon(_kind == 'TRUCK' ? Icons.local_shipping_outlined : Icons.person_outline, size: 18)
                    : null,
                suffixIcon: _refId != null
                    ? Tooltip(
                        message: 'From the list',
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.check_circle,
                              key: const Key('dr-problem-from-list'),
                              size: 16,
                              color: context.mc.toneFg(StatusTone.success)),
                          const SizedBox(width: 4),
                          Text('from list',
                              style: TextStyle(fontSize: 11, color: context.mc.toneFg(StatusTone.success))),
                          const SizedBox(width: 8),
                        ]),
                      )
                    : null,
                counterText: '',
                isDense: true),
          ),
          if (_pickMode && _picking) const LinearProgressIndicator(minHeight: 2),
          if (_pickMode && _picks.isNotEmpty)
            Container(
              key: const Key('dr-problem-picks'),
              constraints: const BoxConstraints(maxHeight: 220),
              margin: const EdgeInsets.only(top: 2, bottom: 4),
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                  for (final p in _picks)
                    ListTile(
                      key: ValueKey('dr-pick-${p.id}'),
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(p.name),
                      onTap: () => _choose(p),
                    ),
                ]),
              ),
            ),
          if (widget.pickJob != null)
            Row(children: [
              Expanded(
                child: Text(_job == null ? 'No job' : 'Job ${_job!.jobNo}',
                    style: TextStyle(fontSize: 13, color: _job == null ? context.mc.faint : null)),
              ),
              if (_job != null)
                IconButton(
                    tooltip: 'Remove job',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _job = null)),
              TextButton.icon(
                  onPressed: _pick, icon: const Icon(Icons.search, size: 16), label: const Text('Pick a job')),
            ]),
          TextField(
            key: const Key('dr-problem-text'),
            controller: _text,
            maxLength: problemTextMax,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
                labelText: 'What happened', errorText: _error, border: const OutlineInputBorder(), isDense: true),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
                onPressed: () => setState(() {
                      _reset();
                      _adding = false;
                    }),
                child: const Text('Cancel')),
            FilledButton(key: const Key('dr-problem-save'), onPressed: _add, child: const Text('Add')),
          ]),
        ]),
      );
}

/// One problem: kind chip, who / what, job no, what happened, and the leader's reply (green) under it.
class _DrProblemCard extends StatefulWidget {
  const _DrProblemCard({super.key, required this.problem, this.onRemove, this.onReply});
  final DrProblem problem;
  final VoidCallback? onRemove;
  final DrProblemReply? onReply;

  @override
  State<_DrProblemCard> createState() => _DrProblemCardState();
}

class _DrProblemCardState extends State<_DrProblemCard> {
  final _reply = TextEditingController();
  bool _changing = false;
  bool _busy = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || widget.onReply == null) return;
    setState(() => _busy = true);
    final ok = await widget.onReply!(widget.problem.key, text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _changing = false;
        _reply.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.problem;
    final mc = context.mc;
    final hasReply = p.reply != null && p.reply!.trim().isNotEmpty;
    final showField = widget.onReply != null && (!hasReply || _changing);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(color: mc.surface2, borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration:
                    BoxDecoration(color: mc.toneBg(StatusTone.warning), borderRadius: BorderRadius.circular(10)),
                child: Text(problemKindLabel(p.kind),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mc.toneFg(StatusTone.warning))),
              ),
              if (p.about != null && p.refId != null)
                Icon(p.kind == 'TRUCK' ? Icons.local_shipping_outlined : Icons.person_outline,
                    size: 14, color: mc.muted),
              if (p.about != null) Text(p.about!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              if (p.jobNo != null) Text(p.jobNo!, style: TextStyle(fontSize: 12, color: mc.muted)),
            ]),
            const SizedBox(height: 4),
            Text(p.text),
            if (hasReply) ...[
              const SizedBox(height: 4),
              Text(problemReplyLine(p),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mc.toneFg(StatusTone.success))),
              if (widget.onReply != null && !_changing)
                TextButton(
                    onPressed: () => setState(() {
                          _changing = true;
                          _reply.text = p.reply ?? '';
                        }),
                    child: const Text('Change reply')),
            ],
            if (showField)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 6),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      key: ValueKey('problem-reply-${p.key}'),
                      controller: _reply,
                      maxLength: problemReplyMax,
                      decoration: const InputDecoration(hintText: 'Your reply', counterText: '', isDense: true),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  TextButton(onPressed: _busy ? null : _send, child: const Text('Reply')),
                ]),
              ),
          ]),
        ),
        if (widget.onRemove != null)
          IconButton(tooltip: 'Remove problem', icon: const Icon(Icons.close, size: 18), onPressed: widget.onRemove),
      ]),
    );
  }
}
