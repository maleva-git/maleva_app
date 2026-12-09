import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/ui/layout_parts.dart';

import 'warehouse_label_pdf.dart';
import 'warehouse_photo_gallery.dart';
import 'warehouse_stock_form.dart';
import 'warehouse_change_history.dart';
import 'warehouse_stock_edit_page.dart';
import 'warehouse_stock_out_page.dart';
import 'warehouse_stock_parts.dart';

/// One stored item as a label on screen: big running number, the port name, the status and pieces left, Stock out,
/// the details, the photo, the QR code (`GET /api/warehouse-stock/{id}/qr`) and the out history (with Undo only when
/// the server says `canUndo`). For showing; printing from the phone is not needed.
class WarehouseStockDetailPage extends StatefulWidget {
  const WarehouseStockDetailPage(
      {super.key, required this.id, this.item, this.api, this.pickPhoto = pickWarehousePhoto, this.onChanged});

  final int id;

  /// Shown at once when the list already has it; the page still reads the server's copy.
  final WarehouseStockItem? item;
  final WarehouseStockApi? api;
  final WarehousePhotoPicker pickPhoto;

  /// Called after a stock out or an undo (the Stored list reads again).
  final VoidCallback? onChanged;

  @override
  State<WarehouseStockDetailPage> createState() => _WarehouseStockDetailPageState();
}

class _WarehouseStockDetailPageState extends State<WarehouseStockDetailPage> {
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();
  late WarehouseStockItem? _item = widget.item;
  String? _error;
  bool _undoing = false;
  bool _printing = false;

  /// The item's change log (ws1-03); null until read, or when the log cannot be read (before ws1-03).
  List<WarehouseStockChange>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadChanges() async {
    try {
      final changes = await _api.changes(widget.id);
      if (mounted) setState(() => _changes = changes);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock changes');
    }
  }

  Future<void> _load() async {
    _loadChanges();
    try {
      final item = await _api.get(widget.id);
      if (mounted) {
        setState(() {
          _item = item;
          _error = null;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock item');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    }
  }

  void _show(WarehouseStockResult result) {
    setState(() {
      _item = result.item;
      _error = null;
    });
    widget.onChanged?.call();
    if (result.message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  Future<void> _stockOut(WarehouseStockItem item) async {
    final result = await openWarehouseStockOut(context, item: item, api: _api, pickPhoto: widget.pickPhoto);
    if (result == null || !mounted) return;
    _show(result);
    _load(); // the server's copy, in case the answer and the detail differ
  }

  Future<void> _edit(WarehouseStockItem item) async {
    final result = await openWarehouseStockEdit(context, item: item, api: _api, pickPhoto: widget.pickPhoto);
    if (result == null || !mounted) return;
    _show(result);
    _load();
  }

  Future<void> _undo(WarehouseStockOut out) async {
    final reason = await askWarehouseUndoReason(context, out);
    if (reason == null || !mounted) return;
    setState(() => _undoing = true);
    try {
      _show(await _api.undoOut(out.id, reason));
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock undo');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _undoing = false);
    }
  }

  /// The WR label as a PDF to the phone's own print screen (AirPrint, the Android print service, any Wi-Fi printer),
  /// owner 2026-11-26. The QR always; the photo when the item has one.
  Future<void> _printLabel(WarehouseStockItem item) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final qr = await _api.qr(item.id);
      final photo = item.hasPhoto ? await _api.photo(item.id).catchError((_) => Uint8List(0)) : null;
      final pdf = await warehouseLabelPdf(item, qr: qr, photo: photo == null || photo.isEmpty ? null : photo);
      await Printing.layoutPdf(name: item.runningNo, format: warehouseLabelFormat, onLayout: (_) async => pdf);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse label print');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(warehousePrintErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: CustomGradientAppBar(
          title: 'Stock label',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: MalevaThemeScope(child: Builder(builder: _body)),
      );

  /// No job yet (ws1-09): it cannot go out until Customer Service links the job; the clues CS works from.
  Widget _noJobBox(WarehouseStockItem item) {
    final c = item.cargo;
    return Container(
      key: const Key('ws-detail-no-job'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        border: Border.all(color: Colors.amber.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('NO JOB YET', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.black87)),
        const SizedBox(height: 4),
        const Text('Customer Service is finding whose cargo it is. It cannot go out until the job is linked.',
            style: TextStyle(fontSize: 13, color: Colors.black87)),
        if (c != null) ...[
          const SizedBox(height: 8),
          if (c.trackingNo.isNotEmpty) KeyValueRow('AWB / tracking no', c.trackingNo),
          if (c.shipper.isNotEmpty) KeyValueRow('Shipper', c.shipper),
          if (c.cargoMarks.isNotEmpty) KeyValueRow('On the cargo', c.cargoMarks),
        ],
      ]),
    );
  }

  Widget _body(BuildContext context) {
    final item = _item;
    if (item == null) {
      if (_error != null) {
        return ListView(padding: const EdgeInsets.all(16), children: [WarehouseErrorBox(_error!, onRetry: _load)]);
      }
      return const Center(child: CircularProgressIndicator());
    }
    final mc = context.mc;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (_error != null) ...[WarehouseErrorBox(_error!, onRetry: _load), const SizedBox(height: 12)],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Text('MALEVA STOCK', style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.w800, color: mc.muted)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(item.runningNo,
                      key: const Key('ws-label-no'),
                      style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(item.portName.isEmpty ? '-' : item.portName.toUpperCase(),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                ),
                // job no and both vessels as big as the port, as on the printed label (owner 2026-11-26)
                const SizedBox(height: 10),
                _BigLine(key: const Key('ws-label-job'), caption: 'JOB NO', value: item.jobNoText),
                _BigLine(key: const Key('ws-label-offload'), caption: 'OFFLOAD VESSEL', value: item.fromShip),
                _BigLine(key: const Key('ws-label-loading'), caption: 'LOADING VESSEL', value: item.forShip),
                // the job's air waybill and BL copy numbers (owner 2026-11-26)
                const SizedBox(height: 6),
                Text('AWB no: ${item.awbNo.trim().isEmpty ? '-' : item.awbNo.trim()}',
                    key: const Key('ws-label-awb'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('BL no: ${item.blNo.trim().isEmpty ? '-' : item.blNo.trim()}',
                    key: const Key('ws-label-bl'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                // who to call about the cargo, and who stocked it in (owner 2026-11-26)
                const SizedBox(height: 6),
                Text('In charge (CS): ${item.inCharge.trim().isEmpty ? '-' : item.inCharge.trim()}',
                    key: const Key('ws-label-incharge'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('Stock in by: ${item.stockInByLabel.isEmpty ? '-' : item.stockInByLabel}',
                    key: const Key('ws-label-stockinby'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: WarehouseImage(
                      key: ValueKey('qr-${item.id}'),
                      load: () => _api.qr(item.id),
                      width: 220,
                      height: 220,
                      fit: BoxFit.contain),
                ),
                const SizedBox(height: 6),
                Text('Scan with any phone camera to read the details.',
                    textAlign: TextAlign.center, style: TextStyle(color: mc.muted, fontSize: 13)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('ws-print-label'),
                    onPressed: _printing ? null : () => _printLabel(item),
                    icon: _printing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.print_outlined),
                    label: const Text('Print label', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  WarehouseStatusChip(item, large: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${item.piecesLeft} of ${item.piecesTotal} pieces left',
                        key: const Key('ws-pieces-left'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
                if (warehouseCanEdit(item)) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const Key('ws-detail-edit'),
                      onPressed: _undoing ? null : () => _edit(item),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
                if (warehouseCanStockOut(item)) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      key: const Key('ws-detail-out'),
                      onPressed: _undoing ? null : () => _stockOut(item),
                      icon: const Icon(Icons.outbox_outlined),
                      label: const Text('Stock out', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
          if (item.noJob) ...[
            const SizedBox(height: 12),
            _noJobBox(item),
          ],
          const SizedBox(height: 12),
          DetailSection(
            title: item.noJob ? 'No job yet' : 'Job ${item.jobNo}',
            icon: Icons.inventory_2_outlined,
            child: Column(children: [
              for (final (label, value) in warehouseJobFacts(
                customer: item.customerName,
                jobType: item.jobType,
                port: item.portName,
                berth: item.berth,
                fromShip: item.fromShip,
                forShip: item.forShip,
                cargo: warehouseCargoText(item.pieces.isEmpty ? item.jobQuantity : item.pieces, item.weight),
              ))
                KeyValueRow(label, value),
              KeyValueRow('Where stored', item.whereStored),
              KeyValueRow('Date in', item.dateIn),
              if (item.createdBy.isNotEmpty) KeyValueRow('Saved by', item.createdBy),
            ]),
          ),
          // how it came and what arrived, typed at stock in (owner 2026-12-07, ws1-08)
          if (item.receipt?.cameRows.isNotEmpty ?? false) ...[
            const SizedBox(height: 12),
            DetailSection(
              key: const Key('ws-detail-came'),
              title: 'How it came',
              icon: Icons.local_shipping_outlined,
              child: Column(children: [for (final (l, v) in item.receipt!.cameRows) KeyValueRow(l, v)]),
            ),
          ],
          if (item.receipt?.arrivedRows.isNotEmpty ?? false) ...[
            const SizedBox(height: 12),
            DetailSection(
              key: const Key('ws-detail-arrived'),
              title: 'What arrived',
              icon: Icons.fact_check_outlined,
              child: Column(children: [for (final (l, v) in item.receipt!.arrivedRows) KeyValueRow(l, v)]),
            ),
          ],
          const SizedBox(height: 12),
          DetailSection(
            title: 'Change history',
            icon: Icons.edit_note,
            child: _changes == null
                ? Text('Changes are not shown yet.', style: TextStyle(color: mc.muted))
                : WarehouseChangeHistory(changes: _changes!, api: _api),
          ),
          const SizedBox(height: 12),
          DetailSection(
            title: 'Out history',
            icon: Icons.history,
            child: WarehouseOutHistory(outs: item.outs, api: _api, busy: _undoing, onUndo: _undo),
          ),
          const SizedBox(height: 12),
          // every photo of the WR, tap to see it large, Take / Upload adds more (owner 2026-11-27)
          DetailSection(
            title: 'Photos (${item.photoCount})',
            icon: Icons.photo_library_outlined,
            child: WarehousePhotoGallery(
              key: ValueKey('gallery-${item.id}-${item.photos.length}'),
              item: item,
              api: _api,
              pickPhoto: widget.pickPhoto,
              readOnly: item.status == 'CANCELLED',
              onChanged: (updated) {
                setState(() => _item = updated);
                widget.onChanged?.call();
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks why a stock out is undone; null when the user keeps it. Undo does not go through without a reason.
Future<String?> askWarehouseUndoReason(BuildContext context, WarehouseStockOut out) =>
    showDialog<String>(context: context, builder: (_) => _UndoReasonDialog(out));

class _UndoReasonDialog extends StatefulWidget {
  const _UndoReasonDialog(this.out);

  final WarehouseStockOut out;

  @override
  State<_UndoReasonDialog> createState() => _UndoReasonDialogState();
}

class _UndoReasonDialogState extends State<_UndoReasonDialog> {
  final _reason = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _reason.text.trim();
    if (text.isEmpty) {
      setState(() => _problem = warehouseUndoReasonNeeded);
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final out = widget.out;
    return AlertDialog(
      title: const Text('Undo stock out'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${out.pieces} ${out.pieces == 1 ? 'piece' : 'pieces'} · ${warehouseReasonLabel(out.reason)} · '
            '${warehouseTimeText(out.outAt)}. The pieces come back to the store.'),
        const SizedBox(height: 12),
        TextField(
          key: const Key('ws-undo-reason'),
          controller: _reason,
          autofocus: true,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Why undo? *',
            hintText: 'e.g. wrong item',
            errorText: _problem,
            border: const OutlineInputBorder(),
          ),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep')),
        FilledButton(key: const Key('ws-undo-confirm'), onPressed: _confirm, child: const Text('Undo stock out')),
      ],
    );
  }
}

/// Who took what out, when and why, newest first; an undone out stays, marked "Undone" with its reason.
/// Undo is shown only when the server says `canUndo`.
class WarehouseOutHistory extends StatelessWidget {
  const WarehouseOutHistory(
      {super.key, required this.outs, required this.api, required this.onUndo, this.busy = false});

  final List<WarehouseStockOut> outs;
  final WarehouseStockApi api;
  final void Function(WarehouseStockOut out) onUndo;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    if (outs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(4),
        child: Text('Nothing has gone out yet.', style: TextStyle(color: mc.muted)),
      );
    }
    return Column(children: [
      for (final out in outs) _row(context, out),
    ]);
  }

  Widget _row(BuildContext context, WarehouseStockOut out) {
    final mc = context.mc;
    final cs = context.cs;
    final faded = out.undone ? TextStyle(color: mc.muted, decoration: TextDecoration.lineThrough) : null;
    return Container(
      key: ValueKey('ws-out-${out.id}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: mc.outline), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                '${out.pieces} ${out.pieces == 1 ? 'piece' : 'pieces'} · ${warehouseReasonLabel(out.reason)}',
                style: const TextStyle(fontWeight: FontWeight.w800).merge(faded),
              ),
              if (out.shipOrTruck.isNotEmpty) Text(out.shipOrTruck, style: faded),
              if (out.deliveredTo.isNotEmpty) Text('Delivered to ${out.deliveredTo}', style: faded),
              Text('${warehouseTimeText(out.outAt)} · ${out.byName.isEmpty ? '-' : out.byName}',
                  style: TextStyle(color: mc.muted, fontSize: 12)),
              if (out.note.isNotEmpty) Text(out.note, style: const TextStyle(fontSize: 13).merge(faded)),
            ]),
          ),
          if (out.hasPhoto)
            GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  child: InteractiveViewer(
                    child: WarehouseImage(load: () => api.outPhoto(out.id), height: 420, fit: BoxFit.contain),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: WarehouseImage(
                    key: ValueKey('ws-out-photo-${out.id}'),
                    load: () => api.outPhoto(out.id),
                    width: 64,
                    height: 64,
                    cacheWidth: 192),
              ),
            ),
        ]),
        if (out.undone)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Undone ${warehouseTimeText(out.undoneAt)}: ${out.undoReason}',
              key: ValueKey('ws-out-undone-${out.id}'),
              style: TextStyle(color: cs.error, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        if (out.canUndo && !out.undone)
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: ValueKey('ws-undo-${out.id}'),
              onPressed: busy ? null : () => onUndo(out),
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Undo'),
            ),
          ),
      ]),
    );
  }
}

/// A small grey caption over a big bold value (the label's job no and vessels), '-' when empty; long names shrink to
/// fit one line.
class _BigLine extends StatelessWidget {
  const _BigLine({super.key, required this.caption, required this.value});

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) {
    final v = value.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        Text(caption,
            style: TextStyle(fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.w800, color: context.mc.muted)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(v.isEmpty ? '-' : v.toUpperCase(),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }
}

/// The words when Print label fails (2026-11-26): an app installed before printing was added has no print part
/// (MissingPluginException), so it says to install the new app; a QR or network error says to try again.
String warehousePrintErrorText(Object e) => e is MissingPluginException
    ? 'Printing needs the new app version. Install the latest Maleva app, then try again.'
    : "Couldn't open the printer. Try again.";
