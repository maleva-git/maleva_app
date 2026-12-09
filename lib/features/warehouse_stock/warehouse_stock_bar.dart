import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_missing_page.dart';
import 'warehouse_stock_page.dart';

/// Clear warehouse buttons at the top of a dashboard (owner 2026-11-26: boarding officers need the warehouse entry
/// too; the side menu item was easy to miss): "Warehouse Stock In", and "Missing stock in (N)" for the jobs AT
/// WAREHOUSE with no WR (owner 2026-11-27: boarding officers see that list too). Shown to the roles the server allows
/// (the boarding roles 500 and 600 among them), never in driver mode.
class WarehouseStockBar extends StatefulWidget {
  const WarehouseStockBar({super.key, this.isTablet = false, this.roleId, this.api});
  final bool isTablet;

  /// For tests; the app uses the signed-in role.
  final int? roleId;

  /// For tests; the app uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;

  @override
  State<WarehouseStockBar> createState() => _WarehouseStockBarState();
}

class _WarehouseStockBarState extends State<WarehouseStockBar> {
  int? _missing;

  WarehouseStockApi? get _api =>
      widget.api ?? (sl.isRegistered<WarehouseStockApi>() ? sl<WarehouseStockApi>() : null);

  bool get _allowed => canOpenWarehouseStock(roleId: widget.roleId ?? AppPreferences.getRoleId(), isDriver: false);

  @override
  void initState() {
    super.initState();
    if (_allowed) _count();
  }

  /// How many jobs are missing their stock in (the number on the button); quiet when it cannot be read.
  Future<void> _count() async {
    final api = _api;
    if (api == null) return;
    try {
      final board = await api.dashboard();
      if (mounted) setState(() => _missing = board.missingStockIn);
    } catch (_) {
      // the button still opens the list, which shows the reason
    }
  }

  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    _count();
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const SizedBox.shrink();
    final pad = EdgeInsets.symmetric(vertical: widget.isTablet ? 14 : 11);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final missing = _missing;
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isTablet ? 16 : 12, 8, widget.isTablet ? 16 : 12, 2),
      child: Row(children: [
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('warehouse-stock-bar'),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1D4ED8), padding: pad, shape: shape), // blue-700
            icon: const Icon(Icons.add_a_photo_outlined, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Warehouse Stock In', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            onPressed: () => _go(WarehouseStockPage(api: widget.api)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('warehouse-missing-bar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFC2410C), // orange-700: needs you
              side: const BorderSide(color: Color(0xFFFDBA74), width: 1.5),
              padding: pad,
              shape: shape,
            ),
            icon: const Icon(Icons.report_problem_outlined, size: 20),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(missing == null ? 'Missing stock in' : 'Missing stock in ($missing)',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            onPressed: () => _go(WarehouseMissingPage(api: widget.api)),
          ),
        ),
      ]),
    );
  }
}
