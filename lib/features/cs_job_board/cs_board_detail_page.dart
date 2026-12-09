import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/ui/premium.dart';

import 'cs_board_api.dart';
import 'cs_board_logic.dart';
import 'cs_board_models.dart';
import 'cs_board_sheets.dart';

/// One job (or enquiry) of the board: every board field edited in place (the same PATCH `/fields` as the web grid),
/// next step + follow-up, group and extra fields (v2), the quick actions, the colour, and the history.
class CsRowDetailPage extends StatefulWidget {
  const CsRowDetailPage({
    super.key,
    required this.api,
    required this.lookups,
    required this.row,
    required this.board,
    required this.today,
    this.onChanged,
    this.onForbidden,
    this.openSaleOrder,
  });

  final CsBoardApi api;
  final CsBoardLookups lookups;
  final CsRow row;

  /// The board the row came from: fields, groups, people, legend, v2Ready.
  final CsBoard board;
  final String today;

  /// A write answered a fresh row (the board replaces it).
  final ValueChanged<CsRow>? onChanged;

  /// A write answered 403: the board shows "View only".
  final VoidCallback? onForbidden;

  /// Opens the job's sale order screen, when the app has one for this account.
  final Future<void> Function(BuildContext context, CsRow row)? openSaleOrder;

  @override
  State<CsRowDetailPage> createState() => _CsRowDetailPageState();
}

class _CsRowDetailPageState extends State<CsRowDetailPage> {
  late CsRow _row = widget.row;
  bool _busy = false;
  bool _viewOnly = false;
  List<CsTimelineEntry>? _history;
  CsJobPreview? _preview;
  bool _previewFailed = false;
  String? _historyError;

  bool get _v2 => widget.board.v2Ready;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadPreview();
  }

  /// The sale order's extra details and the truck from Planning (owner 2026-11-20); a job only, read again after a
  /// save (a new pickup date can mean another plan's truck).
  Future<void> _loadPreview() async {
    if (_row.isEnquiry) return;
    try {
      final preview = await widget.api.preview(_row.id);
      if (mounted) {
        setState(() {
          _preview = preview;
          _previewFailed = false;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS board preview');
      if (mounted) setState(() => _previewFailed = true);
    }
  }

  Future<void> _loadHistory() async {
    try {
      final list = await widget.api.timeline(_row);
      if (mounted) setState(() => _history = list);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS board history');
      if (mounted) setState(() => _historyError = csErrorText(e));
    }
  }

  /// Runs one write; the fresh row replaces this one, a 403 turns "View only" on, any other refusal shows the server's
  /// message.
  Future<bool> _write(Future<CsRow?> Function() call, {String done = 'Saved'}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      final fresh = await call();
      if (!mounted) return true;
      if (fresh != null) {
        setState(() => _row = fresh);
        widget.onChanged?.call(fresh);
      }
      csSnack(context, done);
      _loadHistory();
      _loadPreview();
      return true;
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS board write');
      if (!mounted) return false;
      if (csIsForbidden(e)) {
        setState(() => _viewOnly = true);
        widget.onForbidden?.call();
      }
      csSnack(context, csErrorText(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editField(CsEditable f) async {
    String? value;
    switch (f.kind) {
      case CsFieldKind.text:
        value = await csEditText(context, title: f.label, initial: f.read(_row), maxLength: f.maxLength);
      case CsFieldKind.dateTime:
        final picked = await csPickDateTime(context, initial: dateTimeOf(_row, f.field), title: f.label);
        if (picked == null) return;
        value = picked.value == null ? '' : csFieldDateTime(picked.value!);
      case CsFieldKind.customer:
      case CsFieldKind.jobType:
      case CsFieldKind.person:
      case CsFieldKind.truck:
        final option = await csPickOption(context,
            title: f.label,
            load: _loaderOf(f.kind),
            current: referenceIdOf(_row, f.field),
            canClear: f.kind == CsFieldKind.truck);
        if (option == null) return;
        value = option.id == 0 ? '' : '${option.id}';
    }
    if (value == null || value == (f.kind == CsFieldKind.text ? (f.read(_row) ?? '') : null)) return;
    final v = value;
    await _write(() => widget.api.updateFields(_row, {f.field: v}));
  }

  Future<List<CsOption>> Function() _loaderOf(CsFieldKind kind) => switch (kind) {
        CsFieldKind.customer => widget.lookups.customers,
        CsFieldKind.jobType => widget.lookups.jobTypes,
        CsFieldKind.truck => widget.lookups.trucks,
        _ => () async {
            final people = <int, String>{};
            final me = widget.board.employee;
            if (me != null) people[me.id] = me.name;
            for (final p in widget.board.members) {
              people[p.id] = p.name;
            }
            return [for (final e in people.entries) CsOption(e.key, e.value)]..sort((a, b) => a.name.compareTo(b.name));
          },
      };

  Future<void> _editNextStep() async {
    final text = await csEditText(context,
        title: 'Next step',
        initial: _row.nextStep,
        maxLength: 300,
        multiline: true,
        hint: 'PENDING K1 APPROVAL FROM CUSTOMER');
    if (text == null || text == (_row.nextStep ?? '')) return;
    await _write(() => widget.api.updateExtra(_row, nextStep: text));
  }

  Future<void> _editFollowUp() async {
    final picked = await csPickDay(context, initial: _row.followUpDate, title: 'Follow-up date');
    if (picked == null) return;
    await _write(() => widget.api.updateExtra(_row, followUpDate: picked.value ?? ''));
  }

  Future<void> _editGroup() async {
    final group = await csPickGroup(context, current: _row.group, groups: widget.board.groups);
    if (group == null || group == (_row.group ?? '')) return;
    await _write(() => widget.api.updateExtra(_row, group: group));
  }

  Future<void> _editExtra(CsField f) async {
    final current = _row.extra['${f.id}'] ?? '';
    String? value;
    switch (f.type) {
      case 'TICK':
        value = current == '1' ? '' : '1';
      case 'DATE':
        final picked = await csPickDay(context, initial: current.isEmpty ? null : current, title: f.name);
        if (picked == null) return;
        value = picked.value ?? '';
      case 'CHOICE':
        final options = [for (var i = 0; i < f.choices.length; i++) CsOption(i + 1, f.choices[i])];
        final picked = await csPickOption(context,
            title: f.name,
            load: () async => options,
            current: options.where((o) => o.name == current).firstOrNull?.id,
            canClear: true);
        if (picked == null) return;
        value = picked.id == 0 ? '' : picked.name;
      default:
        value = await csEditText(context, title: f.name, initial: current, maxLength: 500, number: f.type == 'NUMBER');
    }
    if (value == null || value == current) return;
    final v = value;
    await _write(() => widget.api.updateExtra(_row, values: {'${f.id}': v}));
  }

  Future<void> _event(CsAction action) async {
    if (!await csConfirm(context, '${_row.jobNo}: ${action.label}?', yes: action.label)) return;
    await _write(() => widget.api.recordEvent(_row.id, action.type), done: '${_row.jobNo}: recorded');
  }

  /// The job's status from its own step list (owner 2026-11-20, as the web board): the normal sale order status
  /// change, then the job's fresh row.
  Future<void> _changeStatus() async {
    final picked = await csPickOption(context,
        title: 'Status of ${_row.jobNo}', load: () => widget.api.statusChoices(_row.id), current: _row.statusId);
    if (picked == null || picked.id == 0 || picked.id == _row.statusId) return;
    await _write(() => widget.api.changeStatus(_row, picked.id), done: '${_row.jobNo}: status ${picked.name}');
  }

  Future<void> _note() async {
    final text = await csEditText(context, title: 'Add a note', maxLength: 300, multiline: true);
    if (text == null || text.isEmpty) return;
    await _write(() => widget.api.recordEvent(_row.id, 'NOTE', note: text), done: 'Note added');
  }

  Future<void> _colour() async {
    final picked = await csPickColour(context, current: _row.color, label: _row.markLabel, legend: widget.board.legend);
    if (picked == null) return;
    await _write(() => widget.api.setMark(_row, picked.$1, picked.$2), done: 'Colour saved');
  }

  Future<void> _confirmEnquiry() async {
    final jobNo = await csEditText(context, title: 'This enquiry became job', hint: 'MY002605932', maxLength: 30);
    if (jobNo == null || jobNo.isEmpty) return;
    await _write(() => widget.api.confirmEnquiry(_row.id, jobNo), done: 'Enquiry is now job $jobNo');
  }

  Future<void> _cancelEnquiry() async {
    if (!await csConfirm(context, 'Cancel the enquiry for ${_row.customer ?? 'this customer'}?',
        yes: 'Cancel enquiry')) {
      return;
    }
    final ok = await _write(() async {
      await widget.api.cancelEnquiry(_row.id);
      return null;
    }, done: 'Enquiry cancelled');
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final lane = laneMetaOf(_row.lane);
    final mark = csHexColor(_row.color);
    final fields = _v2 ? widget.board.fields.where((f) => f.appliesTo(_row)).toList() : const <CsField>[];
    final due = isFollowUpDue(_row.followUpDate, widget.today);
    return Scaffold(
      backgroundColor: Px.page,
      appBar: AppBar(
        title: Text(_row.isEnquiry ? 'Enquiry' : _row.jobNo),
        actions: [
          if (!_row.isEnquiry && widget.openSaleOrder != null)
            IconButton(
              tooltip: 'Open sale order',
              icon: const Icon(Icons.open_in_new),
              onPressed: () => widget.openSaleOrder!(context, _row),
            ),
        ],
        bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator()) : null,
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        if (_viewOnly)
          Container(
            key: const ValueKey('cs-detail-view-only'),
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Px.amberSoft, borderRadius: BorderRadius.circular(10)),
            child: const Text("View only: you can't change this job.", style: TextStyle(color: Px.amber)),
          ),
        _card(children: [
          Row(children: [
            if (mark != null)
              Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(color: mark, shape: BoxShape.circle)),
            Expanded(
              child: Text(_row.isEnquiry ? 'No job yet' : _row.jobNo,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Px.ink)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: lane.tone.background, borderRadius: BorderRadius.circular(8)),
              child: Text(lane.label,
                  style: TextStyle(color: lane.tone.foreground, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          ]),
          if (!_row.isEnquiry)
            InkWell(
              key: const ValueKey('cs-status'),
              onTap: _busy || _viewOnly ? null : _changeStatus,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  const Text('Status ', style: TextStyle(color: Px.sub)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: csStatusToneOf(_row.status).background, borderRadius: BorderRadius.circular(8)),
                    child: Text(_row.status ?? 'Set status',
                        style: TextStyle(
                            color: csStatusToneOf(_row.status).foreground, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  const Spacer(),
                  if (!_viewOnly) const Text('Change', style: TextStyle(color: Px.blue, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          if (_row.customer != null)
            Text(_row.customer!, style: const TextStyle(fontWeight: FontWeight.w600, color: Px.ink)),
        ]),
        if (!_row.isEnquiry) ...[
          _title('Actions'),
          _card(children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in csJobActions)
                if (a.show(_row))
                  OutlinedButton(
                    key: ValueKey('cs-action-${a.type}'),
                    onPressed: _busy || _viewOnly ? null : () => _event(a),
                    child: Text(a.label),
                  ),
              OutlinedButton.icon(
                key: const ValueKey('cs-action-NOTE'),
                onPressed: _busy || _viewOnly ? null : _note,
                icon: const Icon(Icons.note_add_outlined, size: 18),
                label: const Text('Add note'),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (final (_, label, done) in stepsOf(_row))
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 16, color: done ? Px.green : Px.muted),
                    const SizedBox(width: 4),
                    Text(label, style: TextStyle(color: done ? Px.green : Px.sub)),
                  ]),
                ),
            ]),
          ]),
        ] else ...[
          _title('Enquiry'),
          _card(children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                key: const ValueKey('cs-enquiry-confirm'),
                onPressed: _busy || _viewOnly ? null : _confirmEnquiry,
                child: const Text('Became a job'),
              ),
              OutlinedButton(
                key: const ValueKey('cs-enquiry-cancel'),
                onPressed: _busy || _viewOnly ? null : _cancelEnquiry,
                child: const Text('Cancel enquiry'),
              ),
            ]),
          ]),
        ],
        if (_v2) ...[
          _title('Next step'),
          _card(padding: EdgeInsets.zero, children: [
            _tile('Next step', _row.nextStep, _editNextStep, key: 'cs-edit-nextStep', color: due ? Px.red : null),
            _tile(
              'Follow-up',
              _row.followUpDate == null
                  ? null
                  : isFollowUpOverdue(_row.followUpDate, widget.today)
                      ? '${csShortDay(_row.followUpDate)} (overdue)'
                      : due
                          ? '${csShortDay(_row.followUpDate)} (today)'
                          : csShortDay(_row.followUpDate),
              _editFollowUp,
              key: 'cs-edit-followUp',
              color: due ? Px.red : null,
            ),
            _tile('Group', _row.group, _editGroup, key: 'cs-edit-group'),
          ]),
          if (fields.isNotEmpty) ...[
            _title('Extra fields'),
            _card(padding: EdgeInsets.zero, children: [
              for (final f in fields)
                _tile(f.customer == null ? f.name : '${f.name} (${f.customer})', extraDisplay(f, _row.extra['${f.id}']),
                    () => _editExtra(f),
                    key: 'cs-extra-${f.id}'),
            ]),
          ],
        ],
        if (!_row.isEnquiry) ...[
          _title('Truck from Planning'),
          _card(children: [_truckFromPlanning()]),
          if (_preview != null) ...[
            _title('From the sale order'),
            _card(children: [
              for (final (label, value) in [
                ('Handled by', _preview!.handledBy),
                ('From', _preview!.origin),
                ('To', _preview!.destination),
                ('Pickup address', _preview!.pickupAddress),
                ('Delivery address', _preview!.deliveryAddress),
              ])
                if (value != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Px.sub, fontSize: 12))),
                      Expanded(child: Text(value, style: const TextStyle(color: Px.ink, fontSize: 13))),
                    ]),
                  ),
            ]),
          ],
        ],
        _title('Job details'),
        _card(padding: EdgeInsets.zero, children: [
          for (final f in csEditableFields)
            if (!(f.jobOnly && _row.isEnquiry))
              _tile(f.label, f.read(_row), () => _editField(f), key: 'cs-edit-${f.field}'),
          ListTile(dense: true, title: const Text('Agent'), subtitle: Text(_row.agent ?? '—'), enabled: false),
          _tile('Colour mark', _row.markLabel ?? (_row.color == null ? null : 'Marked'), _colour,
              key: 'cs-edit-colour'),
        ]),
        if (_row.legs.isNotEmpty) ...[
          _title('Vessels'),
          _card(padding: EdgeInsets.zero, children: [
            for (final leg in _row.legs)
              ListTile(
                dense: true,
                leading: Icon(leg.done ? Icons.check_circle : Icons.directions_boat_outlined,
                    color: leg.done ? Px.green : Px.sub, size: 20),
                title: Text('${leg.direction == 'OFFLAND' ? 'Offland' : 'On board'} ${leg.vesselName ?? ''}'),
                subtitle: Text([
                  if (leg.port != null) leg.port!,
                  if ((leg.etb ?? leg.eta) != null) csShortDateTime(leg.etb ?? leg.eta)!,
                  if (leg.quantity != null) leg.quantity!,
                  if (leg.linkedJobNo != null) leg.linkedJobNo!,
                ].join(' · ')),
              ),
          ]),
        ],
        _title('History'),
        _card(children: [
          if (_historyError != null)
            Text(_historyError!, style: const TextStyle(color: Px.red))
          else if (_history == null)
            const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
          else if (_history!.isEmpty)
            const Text('Nothing recorded yet', style: TextStyle(color: Px.sub))
          else
            for (final e in _history!)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(timelineTitle(e), style: const TextStyle(fontWeight: FontWeight.w700, color: Px.ink)),
                  if (timelineText(e).isNotEmpty) Text(timelineText(e), style: const TextStyle(color: Px.ink)),
                  Text([csLongDateTime(e.eventAt), if (e.employeeName != null) e.employeeName!].join(' · '),
                      style: const TextStyle(color: Px.muted, fontSize: 11.5)),
                ]),
              ),
        ]),
      ]),
    );
  }

  /// The plan's truck for the job's pickup day now, else "not planned yet"; older plans below in grey.
  Widget _truckFromPlanning() {
    final p = _preview;
    if (p == null) {
      if (!_previewFailed) return const Text('Loading…', style: TextStyle(color: Px.sub));
      return Row(children: [
        const Expanded(child: Text("Couldn't load the plan.", style: TextStyle(color: Px.sub))),
        TextButton(key: const ValueKey('cs-truck-retry'), onPressed: _loadPreview, child: const Text('Try again')),
      ]);
    }
    final current = p.current;
    return Column(
      key: const ValueKey('cs-truck'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Icons.local_shipping_outlined, size: 18, color: current == null ? Px.muted : Px.green),
          const SizedBox(width: 6),
          Expanded(
            child: Text(current == null ? 'Not planned yet for this pickup day' : csTruckLine(current),
                style: TextStyle(fontWeight: FontWeight.w700, color: current == null ? Px.sub : Px.ink)),
          ),
        ]),
        if (current != null) Text(csPlanLine(current), style: const TextStyle(color: Px.sub, fontSize: 12)),
        for (final o in p.older.take(3))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Older: ${csPlanLine(o)} · ${csTruckLine(o)}', style: const TextStyle(color: Px.muted, fontSize: 11.5)),
          ),
      ],
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 0.4, color: Px.sub)),
      );

  Widget _card({required List<Widget> children, EdgeInsets padding = const EdgeInsets.all(12)}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Px.line)),
          child: Padding(
            padding: padding,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ),
      );

  Widget _tile(String label, String? value, VoidCallback onTap, {required String key, Color? color}) => ListTile(
        key: ValueKey(key),
        dense: true,
        title: Text(label, style: const TextStyle(color: Px.sub, fontSize: 12)),
        subtitle: Text(value == null || value.isEmpty ? 'Tap to add' : value,
            style: TextStyle(
                fontSize: 14,
                color: value == null || value.isEmpty ? Px.muted : (color ?? Px.ink),
                fontWeight: color != null ? FontWeight.w700 : FontWeight.w500)),
        trailing: const Icon(Icons.edit_outlined, size: 18, color: Px.muted),
        onTap: _busy || _viewOnly ? null : onTap,
      );
}
