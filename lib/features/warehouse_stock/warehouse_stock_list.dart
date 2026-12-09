import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/ui/states.dart';

import 'warehouse_stock_parts.dart';

/// Stored items, newest first, with search and a status filter (both on the server) and pull to refresh. Tap a row
/// for its label; "Stock out" on a row that still has pieces.
class WarehouseStockList extends StatefulWidget {
  const WarehouseStockList(
      {super.key,
      required this.api,
      required this.onOpen,
      this.onStockOut,
      this.reloadToken = 0,
      this.initialSearch = ''});

  /// A job number from the warehouse home search (owner 2026-11-17): searched straight away, with the All filter so
  /// items in store and already out both show.
  final String initialSearch;

  final WarehouseStockApi api;
  final void Function(WarehouseStockItem item) onOpen;

  /// Opens the Stock out page for a row (hidden when null or the item is out).
  final void Function(WarehouseStockItem item)? onStockOut;

  /// Changed by the page after a save: the list reads again.
  final int reloadToken;

  @override
  State<WarehouseStockList> createState() => _WarehouseStockListState();
}

class _WarehouseStockListState extends State<WarehouseStockList> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<WarehouseStockItem>? _items;
  String? _error;
  bool _loading = false;
  int _loadNo = 0;
  WarehouseStockFilter _filter = WarehouseStockFilter.inStore;

  @override
  void initState() {
    super.initState();
    final job = warehouseCleanJobNo(widget.initialSearch);
    if (job.isNotEmpty) {
      _search.text = job;
      _filter = WarehouseStockFilter.all;
    }
    _load();
  }

  @override
  void didUpdateWidget(WarehouseStockList old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final no = ++_loadNo;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.list(q: _search.text, status: _filter);
      if (mounted && no == _loadNo) setState(() => _items = items);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock list');
      if (mounted && no == _loadNo) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted && no == _loadNo) setState(() => _loading = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search running no, job, customer, port, place',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _search.clear();
                      _load();
                    }),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(children: [
          for (final f in WarehouseStockFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('ws-filter-${f.query}'),
                label: Text(f.label),
                selected: _filter == f,
                onSelected: (_) {
                  if (_filter == f) return;
                  setState(() => _filter = f);
                  _load();
                },
              ),
            ),
        ]),
      ),
      if (_loading && _items != null) const LinearProgressIndicator(minHeight: 2),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: _body(context))),
    ]);
  }

  Widget _body(BuildContext context) {
    final items = _items;
    if (items == null) {
      if (_error != null) {
        return ListView(padding: const EdgeInsets.all(16), children: [WarehouseErrorBox(_error!, onRetry: _load)]);
      }
      return const SkeletonList();
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: items.isEmpty ? 1 + (_error == null ? 0 : 1) : items.length + (_error == null ? 0 : 1),
      itemBuilder: (context, i) {
        if (_error != null) {
          if (i == 0) {
            return Padding(padding: const EdgeInsets.all(4), child: WarehouseErrorBox(_error!, onRetry: _load));
          }
          i -= 1;
        }
        if (items.isEmpty) {
          return EmptyState(
            title: _search.text.trim().isEmpty && _filter == WarehouseStockFilter.inStore
                ? 'Nothing in store'
                : 'Nothing found',
            icon: Icons.inventory_2_outlined,
          );
        }
        return _row(context, items[i]);
      },
    );
  }

  Widget _row(BuildContext context, WarehouseStockItem item) {
    final mc = context.mc;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.onOpen(item),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 72,
                height: 72,
                child: item.hasPhoto
                    ? WarehouseImage(
                        key: ValueKey('thumb-${item.id}'),
                        load: () => widget.api.photo(item.id),
                        width: 72,
                        height: 72,
                        cacheWidth: 216)
                    : ColoredBox(color: mc.surface2, child: Icon(Icons.no_photography_outlined, color: mc.muted)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(item.runningNo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                  if (item.portName.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: mc.primarySoft, borderRadius: BorderRadius.circular(8)),
                      child: Text(item.portName,
                          style: TextStyle(color: mc.onPrimarySoft, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                ]),
                const SizedBox(height: 2),
                Text([item.jobNoText, item.customerName].where((t) => t.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(item.whereStored,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(children: [
                  WarehouseStatusChip(item),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item.dateIn, style: TextStyle(color: mc.muted, fontSize: 12))),
                  if (widget.onStockOut != null && warehouseCanStockOut(item))
                    OutlinedButton.icon(
                      key: Key('ws-row-out-${item.id}'),
                      onPressed: () => widget.onStockOut!(item),
                      icon: const Icon(Icons.outbox_outlined, size: 18),
                      label: const Text('Stock out'),
                      style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
                    ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
