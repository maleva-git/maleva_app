import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/fuel/fuel_transfer_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/utils/dialog_helper.dart';
import 'package:maleva/core/widgets/searchable_picker_field.dart';

import '../bloc/fuel_transfer_cubit.dart';

/// The driver's Fuel transfer part of the Fuel tab (owner 2026-11-30, change ft1-fuel-transfer): at a port the driver
/// takes fuel out of his truck's tank into a forklift or another truck and records it on the spot. A FUEL TRANSFER
/// button opens the form; below it the month's own transfers, each with delete. The server keeps a driver to
/// transfers out of the truck on his record.
class DriverFuelTransferSection extends StatelessWidget {
  const DriverFuelTransferSection({super.key, required this.month, this.refreshTick = 0});

  /// The month the Fuel tab shows.
  final DateTime month;

  /// Bumped by the tab's pull-to-refresh.
  final int refreshTick;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => FuelTransferCubit(sl<FuelTransferApi>())..load(month),
        child: _TransferList(month: month, refreshTick: refreshTick),
      );
}

class _TransferList extends StatefulWidget {
  const _TransferList({required this.month, required this.refreshTick});

  final DateTime month;
  final int refreshTick;

  @override
  State<_TransferList> createState() => _TransferListState();
}

class _TransferListState extends State<_TransferList> {
  static final _when = DateFormat('dd/MM/yyyy HH:mm');

  @override
  void didUpdateWidget(covariant _TransferList old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) {
      context.read<FuelTransferCubit>().load(widget.month);
    } else if (old.refreshTick != widget.refreshTick) {
      context.read<FuelTransferCubit>().load();
    }
  }

  void _openForm(FuelTransferLookups lookups) {
    final cubit = context.read<FuelTransferCubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DriverFuelTransferForm(
        lookups: lookups,
        onSave: (body) async {
          final problem = await cubit.save(body);
          // the server's refusal is also shown in the form, above SAVE
          if (mounted) toastMsg(problem ?? 'Fuel transfer saved', '', context);
          return problem;
        },
      ),
    );
  }

  Future<void> _delete(FuelTransferRow row) async {
    final cubit = context.read<FuelTransferCubit>();
    final yes = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Delete this fuel transfer?'),
            content: Text('${NumberFormat('#,##0.##').format(row.litres)} L to ${row.toTruck}'
                '${row.at == null ? '' : ' on ${_when.format(row.at!)}'}'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              ElevatedButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
            ],
          ),
        ) ??
        false;
    if (!yes) return;
    final problem = await cubit.delete(row.id);
    if (mounted) toastMsg(problem ?? 'Fuel transfer deleted', '', context);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FuelTransferCubit, FuelTransferState>(builder: (context, state) {
      final lookups = state.lookups;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PSection('Fuel transfer',
            subtitle: 'Fuel from your truck into a forklift or another truck',
            trailing: state.rows.isEmpty
                ? null
                : PChip('${NumberFormat('#,##0.#').format(state.litres)} L', tone: Tone.blue)),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            key: const Key('driver-fuel-transfer'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Px.brand, width: 1.5),
              shape: const StadiumBorder(),
              backgroundColor: Px.card,
            ),
            onPressed: lookups == null ? null : () => _openForm(lookups),
            icon: const Icon(Icons.swap_horiz_rounded, color: Px.brand),
            label: Text('FUEL TRANSFER', style: Px.t(15, weight: FontWeight.w800, color: Px.brand, spacing: 0.4)),
          ),
        ),
        if (lookups != null && !lookups.ready)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(fuelTransferNotReady, style: Px.t(13, weight: FontWeight.w600, color: Px.amber)),
          ),
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(state.error!, style: Px.t(13, weight: FontWeight.w600, color: Px.red)),
          ),
        const PSection('My fuel transfers', subtitle: 'Newest first'),
        if (state.loading && state.rows.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: Px.brand))),
        if (!state.loading && state.rows.isEmpty)
          const PCard(
            child: PEmpty(
              icon: Icons.swap_horiz_rounded,
              title: 'No fuel transfers this month',
              subtitle: 'Tap FUEL TRANSFER when you give fuel at the port.',
            ),
          ),
        for (final r in state.rows)
          PCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            child: Row(children: [
              PIcon(r.toKind.toUpperCase() == 'FORKLIFT' ? Icons.forklift : Icons.local_shipping_rounded,
                  tone: Tone.blue, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${NumberFormat('#,##0.##').format(r.litres)} L to ${r.toTruck}',
                      style: Px.t(16, weight: FontWeight.w800, spacing: -0.3)),
                  const SizedBox(height: 2),
                  Text([if (r.at != null) _when.format(r.at!), r.port].where((s) => s.isNotEmpty).join('  ·  '),
                      style: Px.small),
                  if (r.doneByName.isNotEmpty) Text('Done by ${r.doneByName}', style: Px.small),
                  if (r.remarks.isNotEmpty)
                    Text(r.remarks, maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.small),
                ]),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, color: Px.red),
                onPressed: () => _delete(r),
              ),
            ]),
          ),
      ]);
    });
  }
}

/// The fuel transfer form: date and time, port, from (own truck, read only), to, litres, done by, remark.
/// [onSave] posts the body and answers the server's refusal (shown here) or null when saved.
class DriverFuelTransferForm extends StatefulWidget {
  const DriverFuelTransferForm({super.key, required this.lookups, required this.onSave, this.now});

  final FuelTransferLookups lookups;
  final Future<String?> Function(Map<String, dynamic> body) onSave;

  /// The default date and time (tests); null = now.
  final DateTime? now;

  @override
  State<DriverFuelTransferForm> createState() => _DriverFuelTransferFormState();
}

class _DriverFuelTransferFormState extends State<DriverFuelTransferForm> {
  static final _day = DateFormat('dd/MM/yyyy');
  static final _time = DateFormat('HH:mm');
  late DateTime _at;
  String? _port;
  FuelTransferVehicle? _to;
  FuelTransferPerson? _doneBy;
  final _litres = TextEditingController();
  final _remarks = TextEditingController();
  String? _problem;
  bool _busy = false;

  FuelTransferLookups get _l => widget.lookups;
  FuelTransferVehicle? get _from => _l.myTruck;

  /// Save is off while the office update is not run or the driver has no truck.
  bool get _blocked => !_l.ready || _from == null;

  @override
  void initState() {
    super.initState();
    final now = widget.now ?? DateTime.now();
    _at = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    _doneBy = _l.mePerson;
  }

  @override
  void dispose() {
    _litres.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _at.isAfter(now) ? now : _at,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (picked != null) setState(() => _at = DateTime(picked.year, picked.month, picked.day, _at.hour, _at.minute));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (picked != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute));
  }

  void _pickTo(FuelTransferVehicle? v) {
    setState(() {
      _to = v;
      _problem = null;
      final home = v?.homePort?.trim() ?? '';
      if ((_port ?? '').isEmpty && home.isNotEmpty) _port = home;
    });
  }

  Future<void> _save() async {
    final problem = fuelTransferProblem(
      ready: _l.ready,
      fromTruckId: _from?.id,
      toTruckId: _to?.id,
      port: _port,
      litres: _litres.text,
    );
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final refused = await widget.onSave(fuelTransferBody(
      at: _at,
      port: _port!,
      fromTruckId: _from!.id,
      toTruckId: _to!.id,
      litres: double.parse(_litres.text.trim()),
      doneBy: _doneBy,
      remarks: _remarks.text,
    ));
    if (!mounted) return;
    if (refused == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _busy = false;
        _problem = refused;
      });
    }
  }

  InputDecoration _box(String label, {String? suffix, IconData? icon}) => InputDecoration(
        labelText: label,
        labelStyle: Px.t(14, color: Px.sub),
        suffixText: suffix,
        suffixStyle: Px.t(14, weight: FontWeight.w700, color: Px.sub),
        prefixIcon: icon == null ? null : Icon(icon, color: Px.brand),
        filled: true,
        fillColor: Px.soft,
        border:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.brand, width: 1.5)),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4, left: 2),
        child: Text(text, style: Px.t(13, weight: FontWeight.w700, color: Px.sub)),
      );

  @override
  Widget build(BuildContext context) {
    final from = _from;
    final blockedText = !_l.ready ? fuelTransferNotReady : (from == null ? fuelTransferNoTruck : null);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(context).viewInsets.bottom + 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
              width: 40, height: 4, decoration: BoxDecoration(color: Px.line, borderRadius: BorderRadius.circular(99))),
        ),
        const SizedBox(height: 14),
        Row(children: [
          const PIcon(Icons.swap_horiz_rounded, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Fuel transfer', style: Px.t(20, weight: FontWeight.w800, spacing: -0.3)),
              Text('Fuel from your truck into a forklift or another truck.', style: Px.small),
            ]),
          ),
        ]),
        if (blockedText != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Px.amberSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 20, color: Px.amber),
              const SizedBox(width: 10),
              Expanded(child: Text(blockedText, style: Px.t(14, weight: FontWeight.w600, color: Px.amber))),
            ]),
          ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                  decoration: _box('Date', icon: Icons.event_rounded),
                  child: Text(_day.format(_at), style: Px.t(16, weight: FontWeight.w700))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: _pickTime,
              child: InputDecorator(
                  decoration: _box('Time', icon: Icons.schedule_rounded),
                  child: Text(_time.format(_at), style: Px.t(16, weight: FontWeight.w700))),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: _box('From (your truck)', icon: Icons.local_shipping_rounded),
          child: Text(from?.label ?? fuelTransferNoTruck,
              style: Px.t(16, weight: FontWeight.w700, color: from == null ? Px.red : Px.ink)),
        ),
        const SizedBox(height: 12),
        _label('To'),
        SearchablePickerField<FuelTransferVehicle>(
          key: const Key('fuel-transfer-to'),
          items: _l.toChoices,
          value: _to,
          itemLabel: (v) => v.label,
          hint: 'Forklift or truck that gets the fuel',
          sheetTitle: 'To',
          onChanged: _pickTo,
        ),
        const SizedBox(height: 12),
        _label('Port'),
        SearchablePickerField<String>(
          key: const Key('fuel-transfer-port'),
          items: _l.ports,
          value: _port,
          itemLabel: (p) => p,
          hint: 'Choose the port',
          sheetTitle: 'Port',
          onChanged: (p) => setState(() {
            _port = p;
            _problem = null;
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('fuel-transfer-litres'),
          controller: _litres,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: Px.t(20, weight: FontWeight.w800),
          decoration: _box('Litres', suffix: 'L', icon: Icons.water_drop),
          onChanged: (_) => setState(() => _problem = null),
        ),
        const SizedBox(height: 12),
        _label('Done by'),
        SearchablePickerField<FuelTransferPerson>(
          key: const Key('fuel-transfer-done-by'),
          items: _l.peopleMeFirst,
          value: _doneBy,
          itemLabel: (p) => p.name,
          hint: 'Who did it',
          sheetTitle: 'Done by',
          searchThreshold: 1,
          onChanged: (p) => setState(() => _doneBy = p),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _remarks,
            style: Px.body,
            decoration: _box('Remark (optional)', icon: Icons.notes_rounded)),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_problem!, style: Px.t(14, weight: FontWeight.w700, color: Px.red)),
          ),
        const SizedBox(height: 16),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            key: const Key('fuel-transfer-save'),
            style: ElevatedButton.styleFrom(backgroundColor: Px.brand, elevation: 0, shape: const StadiumBorder()),
            onPressed: _busy || _blocked ? null : _save,
            icon: _busy
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check, color: Colors.white),
            label: Text(_busy ? 'Saving...' : 'SAVE',
                style: Px.t(17, weight: FontWeight.w800, color: Colors.white, spacing: 0.4)),
          ),
        ),
      ]),
    );
  }
}
