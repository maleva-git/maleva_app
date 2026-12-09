import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_stock_detail_page.dart';
import 'warehouse_stock_parts.dart';

/// The job's warehouse running numbers on the sale order (owner 2026-11-17): CS sees "WR-2026-0002 · In store ·
/// Rack 3" and can tell the customer; a tap opens the item (label, QR, history). Shows nothing when the job has no
/// warehouse entry, Warehouse Stock is off, or the entries cannot be read.
class JobWarehouseStrip extends StatefulWidget {
  const JobWarehouseStrip({super.key, required this.saleOrderId, this.api});

  final int saleOrderId;

  /// For tests; the app uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;

  @override
  State<JobWarehouseStrip> createState() => _JobWarehouseStripState();
}

class _JobWarehouseStripState extends State<JobWarehouseStrip> {
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();
  List<WarehouseStockItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.saleOrderId <= 0) return;
    try {
      final items = await _api.byJob(widget.saleOrderId);
      if (mounted) setState(() => _items = items);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Job warehouse entries');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('job-warehouse'),
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Icon(Icons.warehouse_outlined, size: 16, color: Color(0xFF1E3A8A)),
        const Text('Warehouse:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        for (final item in _items)
          ActionChip(
            key: ValueKey('job-warehouse-${item.id}'),
            visualDensity: VisualDensity.compact,
            avatar: WarehouseStatusChip(item),
            label: Text('${item.runningNo} · ${item.whereStored}', overflow: TextOverflow.ellipsis),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => WarehouseStockDetailPage(id: item.id, item: item, api: _api))),
          ),
      ]),
    );
  }
}
