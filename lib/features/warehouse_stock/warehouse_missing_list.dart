import 'package:flutter/material.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// The "Missing stock in" box's tallest height; more jobs scroll inside it (owner 2026-11-27).
const double warehouseMissingBoxHeight = 440;

/// Newest or oldest first in the "Missing stock in" list.
enum WarehouseMissingOrder { newest, oldest }

/// Every job AT WAREHOUSE with no WR, matching every word typed (vessel, job no, customer, port), in the chosen order;
/// a job with no date goes last (owner 2026-11-26, the same as the web). Pure.
List<WarehouseBoardMissing> warehouseFilterMissing(
    List<WarehouseBoardMissing> rows, String search, WarehouseMissingOrder order) {
  String norm(String s) => s.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final words = norm(search).split(' ').where((w) => w.isNotEmpty).toList();
  final hit = [
    for (final r in rows)
      if (words.every((w) => norm('${r.vessel} ${r.jobNo} ${r.customerName} ${r.portName}').contains(w))) r
  ];
  hit.sort((a, b) {
    if (a.since == b.since) return 0;
    if (a.since.isEmpty) return 1;
    if (b.since.isEmpty) return -1;
    return order == WarehouseMissingOrder.newest ? b.since.compareTo(a.since) : a.since.compareTo(b.since);
  });
  return hit;
}

/// The "Missing stock in" list with a vessel search and Newest / Oldest first (owner 2026-11-26).
class WarehouseMissingList extends StatefulWidget {
  const WarehouseMissingList({super.key, required this.rows, required this.onStockIn});

  final List<WarehouseBoardMissing> rows;
  final ValueChanged<String> onStockIn;

  @override
  State<WarehouseMissingList> createState() => _WarehouseMissingListState();
}

class _WarehouseMissingListState extends State<WarehouseMissingList> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  var _order = WarehouseMissingOrder.newest;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = warehouseFilterMissing(widget.rows, _search.text, _order);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: TextField(
          key: const ValueKey('wb-missing-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 20),
            hintText: 'Search vessel, job no, customer',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(children: [
          Expanded(
            child: Text(
              _search.text.trim().isEmpty ? '${widget.rows.length} jobs' : '${shown.length} of ${widget.rows.length} match',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          SegmentedButton<WarehouseMissingOrder>(
            key: const ValueKey('wb-missing-order'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: WarehouseMissingOrder.newest, label: Text('Newest')),
              ButtonSegment(value: WarehouseMissingOrder.oldest, label: Text('Oldest')),
            ],
            selected: {_order},
            onSelectionChanged: (s) => setState(() => _order = s.first),
          ),
        ]),
      ),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No job matches "${_search.text.trim()}".', textAlign: TextAlign.center),
        ),
      if (shown.isNotEmpty)
        // every job inside one box with its own scroll, so the page stays short (owner 2026-11-27)
        Container(
          key: const ValueKey('wb-missing-box'),
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          constraints: const BoxConstraints(maxHeight: warehouseMissingBoxHeight),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.black12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: shown.length > 5,
              child: ListView.separated(
                key: const ValueKey('wb-missing-scroll'),
                controller: _scroll,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: shown.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = shown[i];
                  return ListTile(
                    key: ValueKey('wb-missing-${m.jobNo}'),
                    title: Text(m.jobNo, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text([m.customerName, m.vessel, m.portName, if (m.since.isNotEmpty) 'since ${m.since}']
                        .where((s) => s.isNotEmpty)
                        .join(' · ')),
                    trailing: FilledButton(onPressed: () => widget.onStockIn(m.jobNo), child: const Text('Stock in')),
                  );
                },
              ),
            ),
          ),
        ),
    ]);
  }
}
