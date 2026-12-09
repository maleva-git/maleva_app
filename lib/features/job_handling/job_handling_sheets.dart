import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/sale_order/job_handling_api.dart';
import 'package:maleva/core/widgets/ui/ui.dart';

import 'job_handling_models.dart';

/// The job's History, cancel reason and Handled by sheets (changes js1-js3), the app's form of the web's History
/// panel, Cancel reason dialog and Handled by chip. Bottom sheet on a phone, dialog on a tablet.
Future<T?> _openSheet<T>(BuildContext context, Widget body, {double heightFactor = 0.85}) {
  if (FormFactor.of(context).isTablet) {
    return showDialog<T>(
      context: context,
      useRootNavigator: true,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680), child: MalevaThemeScope(child: body)),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(height: MediaQuery.sizeOf(ctx).height * heightFactor, child: MalevaThemeScope(child: body)),
    ),
  );
}

Widget _header(BuildContext context, IconData icon, String title, {bool busy = false}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
      child: Row(children: [
        Icon(icon),
        const SizedBox(width: 8),
        Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
        IconButton(
            onPressed: busy ? null : () => Navigator.of(context, rootNavigator: true).pop(),
            icon: const Icon(Icons.close)),
      ]),
    );

// ═══ History ═══

/// js1: what happened to the job: status changes and other changes with who, when and which screen; the RTIs it is
/// on; a cancelled job with no reason can be given one here. Read only otherwise.
Future<void> showJobHistorySheet(BuildContext context, {required int saleOrderId, String? jobNo, JobHandlingApi? api}) =>
    _openSheet<void>(context, _JobHistoryBody(saleOrderId: saleOrderId, jobNo: jobNo, api: api ?? sl<JobHandlingApi>()));

class _JobHistoryBody extends StatefulWidget {
  const _JobHistoryBody({required this.saleOrderId, this.jobNo, required this.api});

  final int saleOrderId;
  final String? jobNo;
  final JobHandlingApi api;

  @override
  State<_JobHistoryBody> createState() => _JobHistoryBodyState();
}

class _JobHistoryBodyState extends State<_JobHistoryBody> {
  JobHistory? _history;
  JobCancelReason? _reason;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final history = await widget.api.history(widget.saleOrderId);
      JobCancelReason? reason;
      try {
        reason = await widget.api.cancelReason(widget.saleOrderId);
      } catch (_) {
        reason = null; // the history still shows
      }
      if (mounted) {
        setState(() {
          _history = history;
          _reason = reason;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Job history load');
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final h = _history;
    final jobNo = h?.jobNo ?? widget.jobNo ?? '';
    return Column(children: [
      _header(context, Icons.history_rounded, jobNo.isEmpty ? 'Job history' : 'Job history · $jobNo'),
      Expanded(
        child: _loading && h == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null && h == null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                      if (_reason?.needsReason == true)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: mc.toneBg(StatusTone.warning), borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            Expanded(
                                child: Text('This job is cancelled and has no reason yet.',
                                    style: TextStyle(fontSize: 13, color: mc.toneFg(StatusTone.warning)))),
                            TextButton(
                              onPressed: () async {
                                final saved = await showCancelReasonSheet(context,
                                    saleOrderId: widget.saleOrderId, jobNo: jobNo, api: widget.api);
                                if (saved != null) _load();
                              },
                              child: const Text('Add reason'),
                            ),
                          ]),
                        ),
                      if (h != null && h.rtis.isNotEmpty) ...[
                        _section(context, 'ON RTI'),
                        for (final r in h.rtis)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '${r.rtiNo ?? r.rtiId}${r.rtiDate != null ? ' · ${jobHistoryValue(r.rtiDate)}' : ''}\n'
                              'Pickup: ${jobHistoryValue(r.pickupAddress)} → Delivery: ${jobHistoryValue(r.deliveryAddress)}',
                              style: TextStyle(fontSize: 12, color: mc.muted),
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],
                      _section(context, 'CHANGES'),
                      if (h != null && h.entries.isEmpty)
                        Text('No changes recorded yet. From now on, status and job changes show here.',
                            style: TextStyle(fontSize: 12, color: mc.muted)),
                      for (final e in h?.entries ?? const <JobHistoryEntry>[]) _entry(context, e),
                    ]),
                  ),
      ),
    ]);
  }

  Widget _section(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.mc.muted)),
      );

  Widget _entry(BuildContext context, JobHistoryEntry e) {
    final mc = context.mc;
    final by = jobEntryBy(e);
    final tone = e.eventType == 'STATUS'
        ? StatusTone.info
        : e.eventType == 'CANCEL_REASON'
            ? StatusTone.danger
            : StatusTone.neutral;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: mc.toneFg(tone).withValues(alpha: 0.4), width: 2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(jobEventLabel(e.eventType),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mc.toneFg(tone)))),
          Text(jobHistoryValue(e.eventAt == null || e.eventAt!.length < 16 ? e.eventAt : e.eventAt!.substring(0, 16)),
              style: TextStyle(fontSize: 10, color: mc.muted)),
        ]),
        const SizedBox(height: 2),
        Text(describeJobEntry(e), style: const TextStyle(fontSize: 13)),
        if (by.isNotEmpty) Text(by, style: TextStyle(fontSize: 11, color: mc.muted)),
      ]),
    );
  }
}

// ═══ Cancel reason ═══

/// js2: after a job is saved as cancelled, asks why when the server says it has no reason yet. "Later" closes it; the
/// reason can still be added from the job's History. Never throws.
Future<void> askCancelReasonIfNeeded(BuildContext context,
    {required int saleOrderId, String? jobNo, JobHandlingApi? api}) async {
  if (saleOrderId <= 0) return;
  final a = api ?? sl<JobHandlingApi>();
  try {
    final current = await a.cancelReason(saleOrderId);
    if (!current.needsReason || !context.mounted) return;
    await showCancelReasonSheet(context, saleOrderId: saleOrderId, jobNo: jobNo, api: a);
  } catch (e, st) {
    AppLogger.instance.logError(e, st, 'Cancel reason check');
  }
}

/// js2: pick why the job was cancelled (and words when the reason needs them). Resolves to the saved reason, or
/// null when closed with "Later".
Future<JobCancelReason?> showCancelReasonSheet(BuildContext context,
        {required int saleOrderId, String? jobNo, JobHandlingApi? api}) =>
    _openSheet<JobCancelReason>(
        context, _CancelReasonBody(saleOrderId: saleOrderId, jobNo: jobNo, api: api ?? sl<JobHandlingApi>()),
        heightFactor: 0.75);

class _CancelReasonBody extends StatefulWidget {
  const _CancelReasonBody({required this.saleOrderId, this.jobNo, required this.api});

  final int saleOrderId;
  final String? jobNo;
  final JobHandlingApi api;

  @override
  State<_CancelReasonBody> createState() => _CancelReasonBodyState();
}

class _CancelReasonBodyState extends State<_CancelReasonBody> {
  final TextEditingController _note = TextEditingController();
  List<CancelReasonOption> _options = const [];
  CancelReasonOption? _picked;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
    widget.api.cancelReasons().then((o) {
      if (mounted) setState(() => _options = o);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = '$e');
    }).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final picked = _picked;
    if (!canSaveCancelReason(picked, _note.text) || picked == null) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.api.saveCancelReason(widget.saleOrderId, reason: picked.code, note: _note.text);
      if (!mounted) return;
      showSnack(context, 'Cancel reason saved');
      Navigator.of(context, rootNavigator: true).pop(saved);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, '$e', kind: SnackKind.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final jobNo = widget.jobNo ?? '';
    final canSave = canSaveCancelReason(_picked, _note.text) && !_saving;
    return Column(children: [
      _header(context, Icons.cancel_outlined, jobNo.isEmpty ? 'Why was it cancelled?' : 'Why was $jobNo cancelled?',
          busy: _saving),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (_error != null) Text(_error!, style: TextStyle(color: mc.toneFg(StatusTone.danger))),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in _options)
                    ChoiceChip(
                      label: Text(o.label),
                      selected: _picked?.code == o.code,
                      onSelected: _saving ? null : (_) => setState(() => _picked = o),
                    ),
                ]),
                const SizedBox(height: 14),
                TextField(
                  controller: _note,
                  enabled: !_saving,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: _picked?.noteRequired == true ? 'Note (needed)' : 'Note (optional)',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Kept in the job history.', style: TextStyle(fontSize: 12, color: mc.muted)),
              ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.of(context, rootNavigator: true).pop(),
                  child: const Text('Later')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: canSave ? _save : null,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save reason'),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

// ═══ Handled by ═══

/// js3: "Handled by NAME" for a saved job, with where it came from; a team leader, Admin or Super Admin taps it to
/// move the job to another person (kept in the job history). Shows nothing for a new job or before hb-01.
class JobHandledByChip extends StatefulWidget {
  const JobHandledByChip({super.key, required this.saleOrderId, this.api, this.light = false});

  final int saleOrderId;
  final JobHandlingApi? api;

  /// White text, for a coloured app bar.
  final bool light;

  @override
  State<JobHandledByChip> createState() => _JobHandledByChipState();
}

class _JobHandledByChipState extends State<JobHandledByChip> {
  late final JobHandlingApi _api = widget.api ?? sl<JobHandlingApi>();
  JobHandler? _handler;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant JobHandledByChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.saleOrderId != widget.saleOrderId) _load();
  }

  Future<void> _load() async {
    if (widget.saleOrderId <= 0) {
      setState(() => _handler = null);
      return;
    }
    try {
      final h = await _api.handledBy(widget.saleOrderId);
      if (mounted) setState(() => _handler = h);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Handled by load');
    }
  }

  Future<void> _change() async {
    final h = _handler;
    if (h == null || !h.canChange) return;
    final person = await pickHandlerPerson(context, title: 'Move this job to', api: _api, currentId: h.handledById);
    if (person == null || person.id == h.handledById || !mounted) return;
    try {
      final saved = await _api.changeHandledBy(widget.saleOrderId, person.id);
      if (!mounted) return;
      setState(() => _handler = saved);
      showSnack(context, '${saved.handledByName ?? person.name} now handles this job');
    } catch (e) {
      if (mounted) showSnack(context, '$e', kind: SnackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _handler;
    if (h == null || h.handledByName == null || h.handledByName!.isEmpty) return const SizedBox.shrink();
    final fg = widget.light ? Colors.white : context.mc.toneFg(StatusTone.info);
    final source = handlerSourceText(h.source);
    return InkWell(
      onTap: h.canChange ? _change : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.person_pin_outlined, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Handled by ${h.handledByName}${source.isEmpty ? '' : ' · $source'}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          if (h.canChange) ...[const SizedBox(width: 2), Icon(Icons.edit_outlined, size: 12, color: fg)],
        ]),
      ),
    );
  }
}

/// A searchable list of the people who can handle a job (Customer Service first). Resolves to the person picked,
/// or null when closed.
Future<HandlerPerson?> pickHandlerPerson(BuildContext context,
        {String title = 'Handled by', JobHandlingApi? api, int? currentId}) =>
    _openSheet<HandlerPerson>(context, _PeoplePicker(title: title, api: api ?? sl<JobHandlingApi>(), currentId: currentId));

class _PeoplePicker extends StatefulWidget {
  const _PeoplePicker({required this.title, required this.api, this.currentId});

  final String title;
  final JobHandlingApi api;
  final int? currentId;

  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  List<HandlerPerson> _people = const [];
  String _query = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.api.handlerPeople().then((p) {
      if (mounted) setState(() => _people = p);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = '$e');
    }).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final rows = filterHandlerPeople(_people, _query);
    return Column(children: [
      _header(context, Icons.person_search_outlined, widget.title),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          autofocus: false,
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), hintText: 'Type a name or a role', border: OutlineInputBorder(), isDense: true),
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, textAlign: TextAlign.center))
                : rows.isEmpty
                    ? Center(child: Text('Nobody found', style: TextStyle(color: mc.muted)))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final p = rows[i];
                          return ListTile(
                            dense: true,
                            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(p.roleName),
                            trailing: p.id == widget.currentId ? const Icon(Icons.check_rounded) : null,
                            onTap: () => Navigator.of(context, rootNavigator: true).pop(p),
                          );
                        },
                      ),
      ),
    ]);
  }
}
