import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/models/shared/customer_model.dart';
import 'package:maleva/core/models/shared/employee_model.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/job_handling/job_handling_sheets.dart' show pickHandlerPerson;
import 'package:maleva/features/operations/models/job_status_model.dart';
import 'package:maleva/features/transaction/salesorder/add/view/pick_sheet.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_bloc.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_event.dart';
import 'package:maleva/features/transaction/salesorder/view/bloc/salesorderview_state.dart';
import 'package:maleva/features/transaction/salesorder/view/data/salesorderview_repository.dart';

// The Sales Order filter, made simple (owner 2026-12-05): one-tap date chips, "Dates are" Job date / ETA / Pickup in
// plain words, My jobs / Everyone, pickers that slide up over the list, and Reset / Show jobs. The server search is
// the same as before (same fields to /api/sale-orders/search); only the way to set them changed. The filters in use
// are shown as chips on the list, each removable with one tap.

const _iso = 'yyyy-MM-dd';

/// A quick date range: today, this week (Mon-Sun), this month, last month.
enum DatePreset { today, week, month, lastMonth }

String presetLabel(DatePreset p) => switch (p) {
      DatePreset.today => 'Today',
      DatePreset.week => 'This week',
      DatePreset.month => 'This month',
      DatePreset.lastMonth => 'Last month',
    };

/// From and to (yyyy-MM-dd) of [p] around [today].
(String, String) presetRange(DatePreset p, DateTime today) {
  final d = DateTime(today.year, today.month, today.day);
  final f = DateFormat(_iso);
  return switch (p) {
    DatePreset.today => (f.format(d), f.format(d)),
    DatePreset.week => (
        f.format(d.subtract(Duration(days: d.weekday - 1))),
        f.format(d.add(Duration(days: 7 - d.weekday)))
      ),
    DatePreset.month => (f.format(DateTime(d.year, d.month, 1)), f.format(DateTime(d.year, d.month + 1, 0))),
    DatePreset.lastMonth => (f.format(DateTime(d.year, d.month - 1, 1)), f.format(DateTime(d.year, d.month, 0))),
  };
}

/// The preset [from]-[to] is, or null for other dates.
DatePreset? presetOf(String from, String to, DateTime today) {
  for (final p in DatePreset.values) {
    final (a, b) = presetRange(p, today);
    if (a == from && b == to) return p;
  }
  return null;
}

/// "Today", "This month", or "03 Dec – 10 Dec 2026".
String rangeLabel(String from, String to, DateTime today) {
  final p = presetOf(from, to, today);
  if (p != null) return presetLabel(p);
  final a = DateTime.tryParse(from);
  final b = DateTime.tryParse(to);
  if (a == null || b == null) return '$from – $to';
  if (from == to) return DateFormat('dd MMM yyyy').format(a);
  return '${DateFormat('dd MMM').format(a)} – ${DateFormat('dd MMM yyyy').format(b)}';
}

/// Which date the range looks at (the search's ETA / Pickup switches).
enum DateField { job, eta, pickup }

DateField dateFieldOf(SalesOrderViewLoaded s) =>
    s.checkBoxValuePickUp ? DateField.pickup : (s.checkBoxValueETA ? DateField.eta : DateField.job);

String dateFieldLabel(DateField f) => switch (f) {
      DateField.job => 'Job date',
      DateField.eta => 'ETA',
      DateField.pickup => 'Pickup',
    };

/// Opens the filter over the list.
void showSaleOrderFilter(BuildContext context) {
  final bloc = context.read<SalesOrderViewBloc>();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: BlocBuilder<SalesOrderViewBloc, SalesOrderViewState>(
        builder: (context, state) =>
            state is SalesOrderViewLoaded ? SaleOrderFilterSheet(state: state) : const SizedBox.shrink(),
      ),
    ),
  );
}

class SaleOrderFilterSheet extends StatefulWidget {
  const SaleOrderFilterSheet({super.key, required this.state, this.today});

  final SalesOrderViewLoaded state;

  /// Today (tests pass a fixed one).
  final DateTime? today;

  @override
  State<SaleOrderFilterSheet> createState() => _SaleOrderFilterSheetState();
}

class _SaleOrderFilterSheetState extends State<SaleOrderFilterSheet> {
  late String _from = widget.state.dtpFromDate;
  late String _to = widget.state.dtpToDate;
  late DateField _field = dateFieldOf(widget.state);
  // ETA type: 1 off vessel, 2 loading vessel, 3 both
  late String _etaType = widget.state.etaVal == '1' || widget.state.etaVal == '2' ? widget.state.etaVal : '3';
  late String _cls = widget.state.cls;
  late bool _custom = presetOf(_from, _to, _today) == null;
  late final _jobNo = TextEditingController(text: widget.state.txtJobNo);
  late final _lVessel = TextEditingController(text: widget.state.txtLoadingVessel);
  late final _oVessel = TextEditingController(text: widget.state.txtOffVessel);

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void dispose() {
    _jobNo.dispose();
    _lVessel.dispose();
    _oVessel.dispose();
    super.dispose();
  }

  SalesOrderViewBloc get _bloc => context.read<SalesOrderViewBloc>();

  void _apply() {
    _bloc
      ..add(ViewUpdateFromDate(_from))
      ..add(ViewUpdateToDate(_to))
      ..add(ViewUpdateCls(_cls))
      ..add(_field == DateField.eta ? ViewUpdateRadio(_etaType, _etaType, true) : ViewUpdateRadio('0', '0', false))
      ..add(ViewUpdateCheckbox('checkBoxValuePickUp', _field == DateField.pickup))
      ..add(ViewUpdateTextField('txtJobNo', _jobNo.text.trim()))
      ..add(ViewUpdateTextField('txtLoadingVessel', _lVessel.text.trim()))
      ..add(ViewUpdateTextField('txtOffVessel', _oVessel.text.trim()))
      ..add(LoadSalesOrderView());
    Navigator.of(context).pop();
  }

  /// Back to the list's start: today, by job date, my jobs (Everyone for an admin), nothing else.
  void _reset() {
    final (a, b) = presetRange(DatePreset.today, _today);
    final isAdmin = AppGlobals.storagenew.getString('RulesType') == 'ADMIN';
    setState(() {
      _from = a;
      _to = b;
      _custom = false;
      _field = DateField.job;
      _etaType = '3';
      _cls = '3';
      _jobNo.clear();
      _lVessel.clear();
      _oVessel.clear();
    });
    _bloc
      ..add(ViewCustomerCleared())
      ..add(ViewEmployeeCleared())
      ..add(ViewHandledByCleared())
      ..add(ViewStatusCleared())
      ..add(ViewUpdateCheckbox('checkBoxValueLEmp', !isAdmin));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final preset = _custom ? null : presetOf(_from, _to, _today);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: colour.border, borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 6, 0),
          child: Row(children: [
            Expanded(child: Text('Filter jobs', style: AppTypography.heading2(color: colour.brandDark))),
            IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ── when ──
              _title('When'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in DatePreset.values)
                  _choice(presetLabel(p), preset == p, () {
                    final (a, b) = presetRange(p, _today);
                    setState(() {
                      _from = a;
                      _to = b;
                      _custom = false;
                    });
                  }, key: 'preset-${p.name}'),
                _choice('Pick dates', _custom || preset == null, () => setState(() => _custom = true),
                    key: 'preset-custom', icon: Icons.date_range_rounded),
              ]),
              if (_custom || preset == null) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _dateBox('From', _from, (d) => setState(() => _from = d))),
                  const SizedBox(width: 10),
                  Expanded(child: _dateBox('To', _to, (d) => setState(() => _to = d))),
                ]),
              ],
              const SizedBox(height: 12),
              _sub('Dates are'),
              _segmented<DateField>(
                const [DateField.job, DateField.eta, DateField.pickup],
                _field,
                dateFieldLabel,
                (f) => setState(() => _field = f),
              ),
              if (_field == DateField.eta) ...[
                const SizedBox(height: 8),
                _segmented<String>(const ['3', '1', '2'], _etaType,
                    (v) => switch (v) { '1' => 'Off vessel', '2' => 'Loading vessel', _ => 'Both' },
                    (v) => setState(() => _etaType = v)),
              ],
              const SizedBox(height: 16),
              // ── whose jobs ──
              _title('Whose jobs'),
              _segmented<bool>(const [true, false], s.checkBoxValueLEmp, (v) => v ? 'My jobs' : 'Everyone',
                  (v) => _bloc.add(ViewUpdateCheckbox('checkBoxValueLEmp', v))),
              const SizedBox(height: 8),
              _pickRow(Icons.support_agent_rounded, 'Handled by', s.txtHandledBy, () async {
                final person = await pickHandlerPerson(context, currentId: s.handledById);
                if (person != null) _bloc.add(ViewHandledBySelected(person.name, person.id));
              }, () => _bloc.add(ViewHandledByCleared()), key: 'filter-handled'),
              if (!s.checkBoxValueLEmp)
                _pickRow(Icons.person_outline_rounded, 'Typed by', s.txtEmployee, _pickEmployee,
                    () => _bloc.add(ViewEmployeeCleared()), key: 'filter-employee'),
              const SizedBox(height: 16),
              // ── which jobs ──
              _title('Which jobs'),
              _pickRow(Icons.business_rounded, 'Customer', s.txtCustomer, _pickCustomer,
                  () => _bloc.add(ViewCustomerCleared()), key: 'filter-customer'),
              _pickRow(Icons.flag_outlined, 'Status', s.txtStatus, _pickStatus, () => _bloc.add(ViewStatusCleared()),
                  key: 'filter-status'),
              const SizedBox(height: 8),
              _sub('Clearance'),
              _segmented<String>(const ['3', '1', '2'], _cls,
                  (v) => switch (v) { '1' => 'With', '2' => 'Without', _ => 'All' }, (v) => setState(() => _cls = v)),
              const SizedBox(height: 12),
              _text(_jobNo, 'Job no', Icons.tag_rounded, 'filter-jobno'),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _text(_lVessel, 'Loading vessel', Icons.directions_boat_outlined, 'filter-lvessel')),
                const SizedBox(width: 8),
                Expanded(child: _text(_oVessel, 'Off vessel', Icons.anchor_rounded, 'filter-ovessel')),
              ]),
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: colour.border))),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('filter-reset'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: colour.brand,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _reset,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Reset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const Key('filter-apply'),
                  style: FilledButton.styleFrom(
                      backgroundColor: colour.brand,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _apply,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Show jobs', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  // ── pickers (slide up over the list) ──
  Future<void> _pickCustomer() async {
    final picked = await showPickSheet<CustomerModel>(context,
        title: 'Customer',
        searchHint: 'Type the customer name or code',
        autofocus: true,
        icon: Icons.business_rounded,
        options: () => [for (final c in AppGlobals.CustomerList) PickOption(c, c.AccountName)],
        selected: (c) => c.Id == widget.state.custId);
    if (picked != null) _bloc.add(ViewCustomerSelected(picked.AccountName, picked.Id));
  }

  Future<void> _pickStatus() async {
    final picked = await showPickSheet<JobStatusModel>(context,
        title: 'Status',
        searchHint: 'Search status',
        icon: Icons.flag_outlined,
        options: () => [for (final st in AppGlobals.JobStatusList) PickOption(st, st.Name)],
        selected: (st) => st.Id == widget.state.statusId);
    if (picked != null) _bloc.add(ViewStatusSelected(picked.Name, picked.Id));
  }

  Future<void> _pickEmployee() async {
    final picked = await showPickSheet<EmployeeModel>(context,
        title: 'Typed by',
        searchHint: 'Search name',
        icon: Icons.person_outline_rounded,
        options: () => [for (final e in AppGlobals.EmployeeList) PickOption(e, e.AccountName)],
        refresh: sl.isRegistered<SalesOrderViewRepository>()
            ? () async => AppGlobals.EmployeeList = await sl<SalesOrderViewRepository>().selectEmployee('sales', 'admin')
            : null,
        selected: (e) => e.Id == widget.state.empId);
    if (picked != null) _bloc.add(ViewEmployeeSelected(picked.AccountName, picked.Id));
  }

  // ── small pieces ──
  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
      );

  Widget _sub(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontWeight: FontWeight.w600)),
      );

  Widget _choice(String label, bool on, VoidCallback onTap, {required String key, IconData? icon}) => ChoiceChip(
        key: Key(key),
        selected: on,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        avatar: icon == null ? null : Icon(icon, size: 16, color: on ? Colors.white : colour.brand),
        label: Text(label),
        labelStyle: TextStyle(color: on ? Colors.white : colour.textMain, fontWeight: FontWeight.w600),
        selectedColor: colour.brand,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? colour.brand : colour.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  Widget _segmented<T>(List<T> values, T current, String Function(T) label, ValueChanged<T> onChanged) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: colour.surface, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final v in values)
            Expanded(
              child: GestureDetector(
                key: Key('seg-${label(v)}'),
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: v == current ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: v == current
                        ? const [BoxShadow(color: Color(0x141555F3), blurRadius: 6, offset: Offset(0, 2))]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(label(v),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(color: v == current ? colour.brand : colour.textSub)
                          .copyWith(fontWeight: v == current ? FontWeight.w700 : FontWeight.w500)),
                ),
              ),
            ),
        ]),
      );

  Widget _pickRow(IconData icon, String label, String value, VoidCallback onPick, VoidCallback onClear,
          {required String key}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: Key(key),
            borderRadius: BorderRadius.circular(12),
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: value.isEmpty ? colour.border : colour.brand.withValues(alpha: 0.4)),
              ),
              child: Row(children: [
                Icon(icon, size: 20, color: colour.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: value.isEmpty
                      ? Text('$label: any', style: AppTypography.bodyLarge(color: colour.textSub))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(label, style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontSize: 11)),
                          Text(value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodyLarge(color: colour.textMain, fontWeight: FontWeight.w600)),
                        ]),
                ),
                value.isEmpty
                    ? const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.chevron_right_rounded, color: colour.textSub))
                    : IconButton(
                        tooltip: 'Clear $label',
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: onClear,
                      ),
              ]),
            ),
          ),
        ),
      );

  Widget _text(TextEditingController c, String label, IconData icon, String key) => TextField(
        key: Key(key),
        controller: c,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20, color: colour.brand),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder:
              OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: colour.border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: colour.brand, width: 1.5)),
        ),
      );

  Widget _dateBox(String label, String value, ValueChanged<String> onPicked) {
    final d = DateTime.tryParse(value) ?? _today;
    return InkWell(
      key: Key('date-$label'),
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final p = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(2020), lastDate: DateTime(2100));
        if (p != null) onPicked(DateFormat(_iso).format(p));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: colour.border)),
        child: Row(children: [
          const Icon(Icons.calendar_today_rounded, size: 16, color: colour.brand),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontSize: 11)),
            Text(DateFormat('dd MMM yyyy').format(d), style: AppTypography.bodyLarge(color: colour.textMain)),
          ]),
        ]),
      ),
    );
  }
}

/// The filters in use, as chips on the list: the dates (tap to open the filter) and each other filter with x.
class ActiveFilterChips extends StatelessWidget {
  const ActiveFilterChips({super.key, required this.state, required this.onOpen, this.today});

  final SalesOrderViewLoaded state;
  final VoidCallback onOpen;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final bloc = context.read<SalesOrderViewBloc>();
    void clear(SalesOrderViewEvent e) => bloc
      ..add(e)
      ..add(LoadSalesOrderView());
    final field = dateFieldOf(s);
    final chips = <Widget>[
      _chip(context, Icons.event_rounded,
          '${rangeLabel(s.dtpFromDate, s.dtpToDate, today ?? DateTime.now())}${field == DateField.job ? '' : ' · ${dateFieldLabel(field)}'}',
          onTap: onOpen, key: 'active-dates'),
      _chip(context, s.checkBoxValueLEmp ? Icons.person_rounded : Icons.groups_rounded,
          s.checkBoxValueLEmp ? 'My jobs' : 'Everyone', onTap: onOpen, key: 'active-whose'),
      if (s.txtCustomer.isNotEmpty)
        _chip(context, Icons.business_rounded, s.txtCustomer, onClear: () => clear(ViewCustomerCleared()), key: 'active-customer'),
      if (s.txtStatus.isNotEmpty)
        _chip(context, Icons.flag_outlined, s.txtStatus, onClear: () => clear(ViewStatusCleared()), key: 'active-status'),
      if (s.txtHandledBy.isNotEmpty)
        _chip(context, Icons.support_agent_rounded, s.txtHandledBy,
            onClear: () => clear(ViewHandledByCleared()), key: 'active-handled'),
      if (!s.checkBoxValueLEmp && s.txtEmployee.isNotEmpty)
        _chip(context, Icons.person_outline_rounded, s.txtEmployee,
            onClear: () => clear(ViewEmployeeCleared()), key: 'active-employee'),
      if (s.cls == '1' || s.cls == '2')
        _chip(context, Icons.verified_outlined, s.cls == '1' ? 'With clearance' : 'Without clearance',
            onClear: () => clear(ViewUpdateCls('3')), key: 'active-cls'),
      if (s.txtJobNo.isNotEmpty)
        _chip(context, Icons.tag_rounded, s.txtJobNo,
            onClear: () => clear(ViewUpdateTextField('txtJobNo', '')), key: 'active-jobno'),
      if (s.txtLoadingVessel.isNotEmpty)
        _chip(context, Icons.directions_boat_outlined, s.txtLoadingVessel,
            onClear: () => clear(ViewUpdateTextField('txtLoadingVessel', '')), key: 'active-lvessel'),
      if (s.txtOffVessel.isNotEmpty)
        _chip(context, Icons.anchor_rounded, s.txtOffVessel,
            onClear: () => clear(ViewUpdateTextField('txtOffVessel', '')), key: 'active-ovessel'),
    ];
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final c in chips) Padding(padding: const EdgeInsets.only(right: 6), child: c),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ActionChip(
              key: const Key('active-more'),
              avatar: const Icon(Icons.tune_rounded, size: 16, color: colour.brand),
              label: const Text('Filter'),
              onPressed: onOpen,
              backgroundColor: colour.brandLight,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label,
          {VoidCallback? onTap, VoidCallback? onClear, required String key}) =>
      InputChip(
        key: Key(key),
        avatar: Icon(icon, size: 16, color: colour.brand),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        labelStyle: AppTypography.bodySmall(color: colour.textMain).copyWith(fontWeight: FontWeight.w600),
        onPressed: onTap,
        onDeleted: onClear,
        deleteButtonTooltipMessage: 'Remove',
        deleteIcon: const Icon(Icons.close_rounded, size: 16),
        backgroundColor: Colors.white,
        side: const BorderSide(color: colour.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      );
}
