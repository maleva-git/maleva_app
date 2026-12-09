import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_board.dart';
import 'warehouse_stock_page.dart';

/// The admin's Warehouse tab (owner 2026-11-17, same as the web Super Admin "Warehouse" menu): a chip per port that
/// has warehouse staff (Westport once a Westport employee is added in Employee master, Northport once a Northport one
/// is) and "All ports"; the warehouse dashboard below shows the chosen port.
class WarehousePortsTab extends StatefulWidget {
  const WarehousePortsTab({super.key, this.api});

  /// For tests; the tab uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;

  @override
  State<WarehousePortsTab> createState() => _WarehousePortsTabState();
}

class _WarehousePortsTabState extends State<WarehousePortsTab> {
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();
  final _board = GlobalKey<WarehouseBoardViewState>();
  List<WarehouseTeamPort> _ports = const [];
  String? _error;
  String _port = '';

  @override
  void initState() {
    super.initState();
    _loadPorts();
  }

  Future<void> _loadPorts() async {
    try {
      final ports = await _api.teamPorts();
      if (mounted) setState(() => _ports = ports);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse ports');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    }
  }

  Future<void> _openJob(String jobNo) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => WarehouseStockPage(api: widget.api, initialTab: 1, initialSearch: jobNo)));
    _board.currentState?.reload();
  }

  Widget _chip(String port, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          key: Key('wpt-port-${port.isEmpty ? 'all' : port}'),
          label: Text(label),
          selected: _port == port,
          onSelected: (_) => setState(() => _port = port),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return RefreshIndicator(
      onRefresh: () async {
        await _loadPorts();
        await _board.currentState?.reload();
      },
      child: ListView(padding: const EdgeInsets.all(12), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _chip('', 'All ports'),
            for (final p in _ports) _chip(p.port, '${warehousePortsLabel([p.port])} · ${p.people}'),
          ]),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, style: TextStyle(color: Colors.orange.shade800)),
          )
        else if (_ports.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('No warehouse staff has a port yet. Add the port in Employee master.',
                style: TextStyle(color: mc.muted, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        WarehouseBoardView(key: _board, api: _api, port: _port, onOpenJob: _openJob),
      ]),
    );
  }
}
