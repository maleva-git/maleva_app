import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'warehouse_missing_list.dart';
import 'warehouse_stock_page.dart';
import 'warehouse_stock_parts.dart';

/// "Missing stock in" on its own page (owner 2026-11-27: boarding officers see it too): every job AT WAREHOUSE with
/// no WR, with the vessel / job search and Newest / Oldest, the same list as the warehouse home. Stock in opens the
/// form with the job filled in; the list reads again on the way back.
class WarehouseMissingPage extends StatefulWidget {
  const WarehouseMissingPage({super.key, this.api});

  /// For tests; the page uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;

  @override
  State<WarehouseMissingPage> createState() => _WarehouseMissingPageState();
}

class _WarehouseMissingPageState extends State<WarehouseMissingPage> {
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();
  List<WarehouseBoardMissing>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final board = await _api.dashboard();
      if (mounted) setState(() => _rows = board.missing);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Missing stock in');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    }
  }

  Future<void> _stockIn(String jobNo) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => WarehouseStockPage(api: _api, initialTab: 0, initialSearch: jobNo)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Missing stock in',
        isTablet: MediaQuery.sizeOf(context).width >= 600,
        showBackButton: true,
      ),
      body: MalevaThemeScope(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text('Jobs AT WAREHOUSE with no WR yet. Tap Stock in to save one.',
                  style: TextStyle(fontSize: 13, color: Colors.black54)),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.all(12), child: WarehouseErrorBox(_error!, onRetry: _load)),
            if (rows == null && _error == null)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            if (rows != null && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Every job AT WAREHOUSE has its stock in. Well done.', textAlign: TextAlign.center),
              ),
            if (rows != null && rows.isNotEmpty) WarehouseMissingList(rows: rows, onStockIn: _stockIn),
          ]),
        ),
      ),
    );
  }
}
