import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'warehouse_photo_buttons.dart';
import 'warehouse_place_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'warehouse_signature_pad.dart';
import 'warehouse_stock_form.dart';
import 'warehouse_stock_parts.dart';

/// Opens the Stock out page for [item]; answers the server's result after a save, null when the user goes back.
Future<WarehouseStockResult?> openWarehouseStockOut(BuildContext context,
        {required WarehouseStockItem item, required WarehouseStockApi api, WarehousePhotoPicker? pickPhoto}) =>
    Navigator.of(context).push(MaterialPageRoute<WarehouseStockResult>(
        builder: (_) => WarehouseStockOutPage(item: item, api: api, pickPhoto: pickPhoto ?? pickWarehousePhoto)));

/// Stock out of one item (`POST /api/warehouse-stock/{id}/out`), pre-filled as the web's StockOutDialog: all pieces,
/// the loading ship, now. The form checks the server's rules before sending; the server checks them again.
class WarehouseStockOutPage extends StatefulWidget {
  const WarehouseStockOutPage({super.key, required this.item, required this.api, this.pickPhoto = pickWarehousePhoto});

  final WarehouseStockItem item;
  final WarehouseStockApi api;
  final WarehousePhotoPicker pickPhoto;

  @override
  State<WarehouseStockOutPage> createState() => _WarehouseStockOutPageState();
}

class _WarehouseStockOutPageState extends State<WarehouseStockOutPage> {
  late final _ship = TextEditingController(text: widget.item.forShip);
  final _pieces = TextEditingController();
  final _note = TextEditingController();
  // who collected it (Delivery Note, ws1-10): by truck or returned
  final _collector = TextEditingController();
  final _collectorIc = TextEditingController();
  final _collectorCompany = TextEditingController();
  Uint8List? _signature;
  // Customer Service's open release orders for this WR (ws1-10); picking one fills pieces and who collects
  List<WarehouseReleaseOrder> _releases = const [];
  WarehouseReleaseOrder? _release;
  bool _part = false;
  String? _reason;

  /// Delivered by truck: where to (owner 2026-11-17), from the place list loaded when by truck is picked.
  WarehousePlace? _place;
  List<WarehousePlace>? _places;

  /// Null = now (sent empty, so the server takes its own clock).
  DateTime? _outAt;
  File? _photo;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReleases();
  }

  /// Open / ready release orders; none before ws1-10 (then the box is not shown).
  Future<void> _loadReleases() async {
    try {
      final all = await widget.api.releaseOrdersOf(_item.id);
      if (mounted) setState(() => _releases = all.where((r) => r.isOpen).toList());
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse release orders');
    }
  }

  void _pickRelease(int? id) {
    final ro = _releases.where((r) => r.id == id).firstOrNull;
    setState(() {
      _release = ro;
      if (ro == null) return;
      if (ro.pieces >= _item.piecesLeft) {
        _part = false;
      } else {
        _part = true;
        _pieces.text = '${ro.pieces}';
      }
      if (ro.collectBy.isNotEmpty && _collectorCompany.text.trim().isEmpty) _collectorCompany.text = ro.collectBy;
      if (ro.vehicleNo.isNotEmpty && (_ship.text.trim().isEmpty || _ship.text == _item.forShip)) _ship.text = ro.vehicleNo;
    });
  }

  @override
  void dispose() {
    _ship.dispose();
    _pieces.dispose();
    _note.dispose();
    _collector.dispose();
    _collectorIc.dispose();
    _collectorCompany.dispose();
    super.dispose();
  }

  WarehouseStockItem get _item => widget.item;

  Future<void> _pickTime() async {
    final now = warehouseMalaysiaNow();
    final start = _outAt ?? now;
    final dateIn = DateTime.tryParse(_item.dateIn);
    final first = dateIn == null || dateIn.isAfter(now) ? DateTime(now.year - 1) : dateIn;
    final day = await showDatePicker(
      context: context,
      initialDate: start.isBefore(first) ? first : start,
      firstDate: first,
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
    if (time == null || !mounted) return;
    setState(() => _outAt = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final file = await widget.pickPhoto(source);
      if (file != null && mounted) setState(() => _photo = file);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock out photo');
      if (mounted) setState(() => _error = 'Could not open the camera: $e');
    }
  }

  /// Opens the place list with a search box; the chosen place is where the truck delivered it.
  Future<void> _choosePlace() async {
    if (_places == null) {
      try {
        final places = await widget.api.places();
        if (!mounted) return;
        setState(() => _places = places);
      } catch (e, st) {
        AppLogger.instance.logError(e, st, 'Warehouse places');
        if (mounted) setState(() => _error = warehouseStockErrorText(e));
        return;
      }
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<WarehousePlace>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WarehousePlacePicker(places: _places ?? const []),
    );
    if (picked != null && mounted) {
      setState(() {
        _place = picked;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final photo = _photo;
    final problem = warehouseStockOutProblem(
            item: _item, part: _part, pieces: _pieces.text, reason: _reason, hasPhoto: photo != null, placeId: _place?.id) ??
        (warehouseNeedsCollector(_reason) && _collector.text.trim().isEmpty ? warehouseCollectorNeeded : null);
    if (problem != null || photo == null) {
      setState(() => _error = problem ?? warehouseOutPhotoRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.api.stockOut(_item.id,
          fields: WarehouseStockApi.outFields(
            pieces: _part ? _pieces.text : '',
            reason: _reason!,
            shipOrTruck: _ship.text,
            outAt: _outAt == null ? '' : warehouseOutAtText(_outAt!),
            note: _note.text,
            placeId: _place?.id,
            collectorName: _collector.text,
            collectorIc: _collectorIc.text,
            collectorCompany: _collectorCompany.text,
            releaseOrderId: _release?.id,
          ),
          photo: photo,
          signature: _signature);
      if (mounted) Navigator.of(context).pop(result);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock out');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: CustomGradientAppBar(
          title: 'Stock out ${_item.runningNo}',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: MalevaThemeScope(child: Builder(builder: _body)),
      );

  Widget _body(BuildContext context) {
    final mc = context.mc;
    final item = _item;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Row(children: [
          Expanded(
            child: Text('${item.jobNo} · ${item.customerName}',
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          WarehouseStatusChip(item),
        ]),
        if (_releases.isNotEmpty) ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            key: const Key('wso-release'),
            initialValue: _release?.id,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Release order from Customer Service',
              border: const OutlineInputBorder(),
              filled: true,
              fillColor: Colors.lightBlue.shade50,
            ),
            items: [
              const DropdownMenuItem<int>(value: null, child: Text('None (not asked by CS)')),
              for (final r in _releases)
                DropdownMenuItem(value: r.id, child: Text(r.text, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _saving ? null : _pickRelease,
          ),
        ],
        const SizedBox(height: 16),
        Text('Pieces going out (${item.piecesLeft} of ${item.piecesTotal} left)',
            style: TextStyle(color: mc.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          key: const Key('wso-mode'),
          segments: [
            ButtonSegment(value: false, label: Text('All (${item.piecesLeft})')),
            const ButtonSegment(value: true, label: Text('Part')),
          ],
          selected: {_part},
          onSelectionChanged: _saving ? null : (v) => setState(() => _part = v.first),
        ),
        if (_part) ...[
          const SizedBox(height: 10),
          TextField(
            key: const Key('wso-pieces'),
            controller: _pieces,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Pieces *',
              hintText: '1 to ${item.piecesLeft}',
              border: const OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: const Key('wso-reason'),
          initialValue: _reason,
          decoration: const InputDecoration(labelText: 'Reason *', border: OutlineInputBorder()),
          hint: const Text('Pick a reason'),
          items: [
            for (final (code, label) in warehouseOutReasons) DropdownMenuItem(value: code, child: Text(label)),
          ],
          onChanged: _saving ? null : (v) => setState(() => _reason = v),
        ),
        if (warehouseNeedsPlace(_reason)) ...[
          const SizedBox(height: 16),
          InkWell(
            key: const Key('wso-place'),
            onTap: _saving ? null : _choosePlace,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Delivered to *',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.place_outlined),
              ),
              child: Text(_place?.name ?? 'Choose the place',
                  style: TextStyle(fontSize: 16, color: _place == null ? mc.muted : null)),
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          key: const Key('wso-ship'),
          controller: _ship,
          maxLength: 200,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: warehouseNeedsPlace(_reason) ? 'Truck number' : 'Ship or truck',
            hintText: warehouseNeedsPlace(_reason) ? 'e.g. WXY 1234' : 'e.g. vessel name or truck number',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Out date/time (Malaysia)', border: OutlineInputBorder()),
          child: Row(children: [
            Expanded(
              child: Text(
                _outAt == null ? 'Now' : warehouseTimeText(warehouseOutAtText(_outAt!)),
                key: const Key('wso-at'),
                style: const TextStyle(fontSize: 16),
              ),
            ),
            if (_outAt != null)
              TextButton(onPressed: _saving ? null : () => setState(() => _outAt = null), child: const Text('Now')),
            TextButton.icon(
              onPressed: _saving ? null : _pickTime,
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Change'),
            ),
          ]),
        ),
        if (warehouseNeedsCollector(_reason)) ...[
          const SizedBox(height: 16),
          _collectorPart(),
        ],
        const SizedBox(height: 16),
        _photoPart(),
        const SizedBox(height: 16),
        TextField(
          key: const Key('wso-note'),
          controller: _note,
          maxLength: 500,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[WarehouseErrorBox(_error!), const SizedBox(height: 12)],
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            key: const Key('wso-save'),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.outbox_outlined),
            label: Text(_saving ? 'Saving…' : 'Save stock out', style: const TextStyle(fontSize: 17)),
          ),
        ),
      ],
    );
  }

  /// Who collected it, on the Delivery Note (ws1-10): name (needed), IC, company and their signature.
  Widget _collectorPart() {
    final mc = context.mc;
    InputDecoration deco(String label, {String? hint}) =>
        InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), counterText: '');
    return Container(
      key: const Key('wso-collected-by'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(border: Border.all(color: mc.outline), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Collected by (on the Delivery Note)', style: TextStyle(fontWeight: FontWeight.w700, color: mc.muted)),
        const SizedBox(height: 8),
        TextField(
          key: const Key('wso-collector'),
          controller: _collector,
          maxLength: 100,
          enabled: !_saving,
          textCapitalization: TextCapitalization.words,
          decoration: deco('Name *', hint: 'As on their IC'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('wso-ic'),
              controller: _collectorIc,
              maxLength: 30,
              enabled: !_saving,
              textCapitalization: TextCapitalization.characters,
              decoration: deco('IC / ID no'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('wso-company'),
              controller: _collectorCompany,
              maxLength: 150,
              enabled: !_saving,
              decoration: deco('Company'),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        WarehouseSignaturePad(
          key: const Key('wso-signature'),
          label: 'Their signature',
          enabled: !_saving,
          onChanged: (png) => setState(() => _signature = png),
        ),
      ]),
    );
  }

  Widget _photoPart() {
    final photo = _photo;
    if (photo == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Photo of the cargo going out *', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        WarehousePhotoButtons(keyPrefix: 'wso', enabled: !_saving, onPick: _takePhoto),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(photo,
            key: const Key('wso-photo-preview'),
            height: 200,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Text('Photo taken')))),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _saving ? null : () => _takePhoto(ImageSource.camera),
            icon: const Icon(Icons.replay),
            label: const Text('Retake'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _saving ? null : () => setState(() => _photo = null),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove'),
          ),
        ),
      ]),
    ]);
  }
}
