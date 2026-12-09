import 'dart:io';

import 'package:flutter/material.dart';
import 'warehouse_photo_buttons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/ui/layout_parts.dart';

import 'warehouse_stock_form.dart';
import 'warehouse_stock_parts.dart';

/// Opens the Edit page for [item]; answers the server's result after a save or a cancel, null when the user goes back.
Future<WarehouseStockResult?> openWarehouseStockEdit(BuildContext context,
        {required WarehouseStockItem item, required WarehouseStockApi api, WarehousePhotoPicker? pickPhoto}) =>
    Navigator.of(context).push(MaterialPageRoute<WarehouseStockResult>(
        builder: (_) => WarehouseStockEditPage(item: item, api: api, pickPhoto: pickPhoto ?? pickWarehousePhoto)));

/// Edit a stock in (`PUT /api/warehouse-stock/{id}`, owner 2026-11-17), the same as the web's Edit: where stored,
/// port, photo, pieces only before any stock out, a reason, and "What will change" exactly as the log will keep it.
/// Cancel (wrong job) shows only on the day it was saved and before any stock out.
class WarehouseStockEditPage extends StatefulWidget {
  const WarehouseStockEditPage({super.key, required this.item, required this.api, this.pickPhoto = pickWarehousePhoto});

  final WarehouseStockItem item;
  final WarehouseStockApi api;
  final WarehousePhotoPicker pickPhoto;

  @override
  State<WarehouseStockEditPage> createState() => _WarehouseStockEditPageState();
}

class _WarehouseStockEditPageState extends State<WarehouseStockEditPage> {
  late final _where = TextEditingController(text: widget.item.whereStored);
  late final _pieces = TextEditingController(text: widget.item.pieces);
  late final _count = TextEditingController(text: '${widget.item.piecesTotal}');
  final _reason = TextEditingController();
  final _cancelReason = TextEditingController();
  List<String> _ports = const [];
  String _port = '';
  File? _photo;
  bool _saving = false;
  bool _cancelOpen = false;
  String? _error;

  WarehouseStockItem get _item => widget.item;
  bool get _piecesOpen => warehouseCanEditPieces(_item);

  @override
  void initState() {
    super.initState();
    for (final c in [_where, _pieces, _count, _reason]) {
      c.addListener(() => setState(() => _error = null));
    }
    _loadPorts();
  }

  @override
  void dispose() {
    for (final c in [_where, _pieces, _count, _reason, _cancelReason]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPorts() async {
    try {
      final ports = await widget.api.ports();
      if (!mounted) return;
      setState(() {
        _ports = ports;
        if (_port.isEmpty) _port = warehouseJobPortInList(_job, ports);
      });
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock ports');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    }
  }

  /// The item's port as a job, for [warehouseJobPortInList].
  WarehouseJob get _job => WarehouseJob.fromJava({'portName': _item.portName, 'berth': _item.berth});

  List<String> get _changes => warehouseEditChanges(_item,
      whereStored: _where.text, port: _port, pieces: _pieces.text, piecesCount: _count.text, newPhoto: _photo != null);

  String? _problem() {
    if (_where.text.trim().isEmpty) return 'Type where the cargo is stored.';
    if (_port.isEmpty) return warehousePickPort;
    if (_piecesOpen) {
      final countProblem = warehousePiecesCountProblem(_count.text);
      if (countProblem != null) return countProblem;
    }
    if (_changes.isEmpty) return warehouseNothingChanged;
    if (_reason.text.trim().isEmpty) return warehouseEditReasonNeeded;
    return null;
  }

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final file = await widget.pickPhoto(source);
      if (file != null && mounted) setState(() => _photo = file);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock edit photo');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final problem = _problem();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await widget.api.edit(_item.id,
          whereStored: _where.text,
          port: _port,
          pieces: _piecesOpen ? _pieces.text : null,
          piecesCount: _piecesOpen ? _count.text : null,
          reason: _reason.text,
          photo: _photo);
      if (mounted) Navigator.of(context).pop(result);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock edit');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel() async {
    if (_saving) return;
    if (_cancelReason.text.trim().isEmpty) {
      setState(() => _error = warehouseCancelReasonNeeded);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await widget.api.cancel(_item.id, _cancelReason.text);
      if (mounted) Navigator.of(context).pop(result);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock cancel');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final changes = _changes;
    return Scaffold(
      appBar: CustomGradientAppBar(
          title: 'Edit ${_item.runningNo}', isTablet: MediaQuery.sizeOf(context).width >= 600, showBackButton: true),
      body: MalevaThemeScope(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Text('Job ${_item.jobNo} · ${_item.customerName}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
                'The running number and job do not change. Every change is kept in the history with your name, '
                'the time and the reason.',
                style: TextStyle(color: mc.muted, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              key: const Key('wse-where'),
              controller: _where,
              maxLength: 300,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Where stored *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey('wse-port|$_port|${_ports.length}'),
              initialValue: _port.isEmpty ? null : _port,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Port *', border: OutlineInputBorder()),
              hint: Text(_ports.isEmpty ? 'Loading ports…' : 'Pick the port'),
              items: [
                for (final p in _ports) DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis))
              ],
              onChanged: _saving ? null : (v) => setState(() => _port = v ?? ''),
            ),
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: const Key('wse-pieces'),
                  controller: _pieces,
                  enabled: _piecesOpen && !_saving,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Pieces', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  key: const Key('wse-count'),
                  controller: _count,
                  enabled: _piecesOpen && !_saving,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Number', border: OutlineInputBorder()),
                ),
              ),
            ]),
            if (!_piecesOpen)
              Text('Pieces are locked: something has already gone out. Undo the stock out first to change them.',
                  key: const Key('wse-pieces-locked'), style: TextStyle(color: mc.muted, fontSize: 13)),
            const SizedBox(height: 12),
            _photoPart(),
            const SizedBox(height: 16),
            TextField(
              key: const Key('wse-reason'),
              controller: _reason,
              maxLength: 300,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Why are you changing it? *',
                hintText: 'e.g. moved for space, typed the wrong rack',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DetailSection(
              title: 'What will change',
              icon: Icons.compare_arrows,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (changes.isEmpty) Text('Nothing yet.', style: TextStyle(color: mc.muted)),
                for (final c in changes)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('• $c', key: ValueKey('wse-change-$c'))),
              ]),
            ),
            if (_error != null) ...[const SizedBox(height: 8), WarehouseErrorBox(_error!)],
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('wse-save'),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save change', style: const TextStyle(fontSize: 16)),
              ),
            ),
            if (warehouseCanCancel(_item, warehouseMalaysiaToday())) ...[
              const SizedBox(height: 24),
              const Divider(),
              if (!_cancelOpen)
                TextButton(
                  key: const Key('wse-cancel-open'),
                  onPressed: _saving ? null : () => setState(() => _cancelOpen = true),
                  child: const Text('Wrong job? Cancel this stock in', style: TextStyle(color: Colors.red)),
                )
              else ...[
                Text('${_item.runningNo} will show as Cancelled and its number is not used again. Then save a new '
                    'stock in on the right job.'),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('wse-cancel-reason'),
                  controller: _cancelReason,
                  maxLength: 300,
                  decoration: const InputDecoration(
                      labelText: 'Why cancel? *', hintText: 'e.g. picked the wrong job', border: OutlineInputBorder()),
                ),
                Row(children: [
                  FilledButton(
                    key: const Key('wse-cancel'),
                    style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                    onPressed: _saving ? null : _cancel,
                    child: const Text('Cancel stock in'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => setState(() => _cancelOpen = false), child: const Text('Keep it')),
                ]),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _photoPart() {
    final photo = _photo;
    if (photo == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('New photo (only if the old one is wrong)', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        WarehousePhotoButtons(keyPrefix: 'wse', enabled: !_saving, onPick: _takePhoto),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(photo,
            key: const Key('wse-photo-preview'),
            height: 180,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(height: 60, child: Center(child: Text('New photo taken')))),
      ),
      TextButton.icon(
          onPressed: _saving ? null : () => setState(() => _photo = null),
          icon: const Icon(Icons.close),
          label: const Text('Keep the old photo')),
    ]);
  }
}
