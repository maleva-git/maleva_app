import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// A picture from a signed-in endpoint (the item's photo or QR), fetched once and drawn from memory.
class WarehouseImage extends StatefulWidget {
  const WarehouseImage(
      {super.key, required this.load, this.width, this.height, this.fit = BoxFit.cover, this.cacheWidth});

  final Future<Uint8List> Function() load;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Decode smaller than the file (list thumbnails).
  final int? cacheWidth;

  @override
  State<WarehouseImage> createState() => _WarehouseImageState();
}

class _WarehouseImageState extends State<WarehouseImage> {
  late Future<Uint8List> _bytes = widget.load();

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    Widget box(Widget child) => SizedBox(width: widget.width, height: widget.height, child: Center(child: child));
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if (snap.hasError) {
          return GestureDetector(
            onTap: () => setState(() => _bytes = widget.load()),
            child: box(Icon(Icons.broken_image_outlined, color: mc.muted)),
          );
        }
        final data = snap.data;
        if (data == null) {
          return box(const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
        }
        return Image.memory(data,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => box(Icon(Icons.broken_image_outlined, color: mc.muted)));
      },
    );
  }
}

/// A red box with the server's reason (or the set-up step still to do).
class WarehouseErrorBox extends StatelessWidget {
  const WarehouseErrorBox(this.message, {super.key, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.mc.dangerSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.error.withValues(alpha: 0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, color: cs.error),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: cs.error, fontWeight: FontWeight.w600))),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

/// The job's details as read-only rows (form and label).
List<(String, String)> warehouseJobFacts({
  required String customer,
  required String jobType,
  required String port,
  required String berth,
  required String fromShip,
  required String forShip,
  required String cargo,
  String? awbNo,
  String? blNo,
}) =>
    [
      ('Customer', customer),
      ('Job type', jobType),
      ('Port', berth.isNotEmpty && berth != port ? '$port ($berth)' : port),
      ('Offload vessel', fromShip),
      ('Loading vessel', forShip),
      // the job card also shows the AWB and BL copy numbers (owner 2026-11-26); a stored item has none
      if (awbNo != null) ('Air waybill (AWB) no', awbNo),
      if (blNo != null) ('BL copy no', blNo),
      ('Cargo / weight', cargo),
    ];

List<(String, String)> warehouseFactsOfJob(WarehouseJob j) => warehouseJobFacts(
      customer: j.customerName,
      jobType: j.jobType,
      port: j.portName,
      berth: j.berth,
      fromShip: j.fromShip,
      forShip: j.forShip,
      cargo: warehouseCargoText(j.quantity, j.weight),
      awbNo: j.awbNo,
      blNo: j.blNo,
    );

/// In store (green) / Part out "2 of 5 left" (amber) / Out (grey), as the web's StatusChip.
class WarehouseStatusChip extends StatelessWidget {
  const WarehouseStatusChip(this.item, {super.key, this.large = false});

  final WarehouseStockItem item;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final tone = switch (item.status) {
      warehouseStatusCancelled => StatusTone.danger,
      warehouseStatusOut => StatusTone.neutral,
      warehouseStatusPartOut => StatusTone.warning,
      _ => StatusTone.success,
    };
    return Container(
      key: ValueKey('ws-status-${item.id}'),
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 8, vertical: large ? 5 : 2),
      decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(20)),
      child: Text(warehouseStatusText(item),
          style: TextStyle(color: mc.toneFg(tone), fontWeight: FontWeight.w800, fontSize: large ? 15 : 12)),
    );
  }
}
