import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_stock_parts.dart';

/// Every change of one item, newest first (owner 2026-11-17): one card per save with who, when, each field
/// "old → new" (a photo change shows the old and new picture) and the reason. A cancel reads "Status: In store → Cancelled".
class WarehouseChangeHistory extends StatelessWidget {
  const WarehouseChangeHistory({super.key, required this.changes, required this.api});

  final List<WarehouseStockChange> changes;
  final WarehouseStockApi api;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    if (changes.isEmpty) return Text('Not changed since stock in.', style: TextStyle(color: mc.muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final save in warehouseChangeSaves(changes))
        Container(
          key: ValueKey('ws-change-${save.first.editNo}'),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(border: Border.all(color: mc.outline), borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(save.first.action == 'CANCEL' ? 'Cancelled' : 'Changed',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color:
                          save.first.action == 'CANCEL' ? Colors.red.shade700 : Theme.of(context).colorScheme.primary)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    '${warehouseTimeText(save.first.changedAt)} · ${save.first.byName.isEmpty ? '—' : save.first.byName}',
                    style: TextStyle(color: mc.muted, fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 4),
            for (final c in save)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: c.isPhoto
                    ? Row(children: [
                        Text('${c.fieldLabel}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                        _photo(c, newOne: false),
                        const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('→')),
                        _photo(c, newOne: true),
                      ])
                    : Text.rich(TextSpan(children: [
                        TextSpan(text: '${c.fieldLabel}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: warehouseChangeText(c)),
                      ])),
              ),
            const SizedBox(height: 4),
            Text('Reason: ${save.first.reason}', style: TextStyle(fontSize: 13, color: mc.muted)),
          ]),
        ),
    ]);
  }

  Widget _photo(WarehouseStockChange c, {required bool newOne}) {
    final has = newOne ? c.newPhoto : c.oldPhoto;
    if (!has) return const Text('no photo');
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: WarehouseImage(
          key: ValueKey('ws-change-photo-${c.id}-$newOne'),
          load: () => api.changePhoto(c.id, newOne: newOne),
          width: 56,
          height: 56,
          fit: BoxFit.cover),
    );
  }
}
