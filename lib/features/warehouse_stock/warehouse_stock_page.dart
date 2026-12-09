import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'warehouse_stock_detail_page.dart';
import 'warehouse_stock_form.dart';
import 'warehouse_stock_list.dart';
import 'warehouse_stock_out_page.dart';

/// The web's `/warehouse-stock-in`, the same path in the app's router.
const String warehouseStockPath = '/warehouse-stock-in';

/// Warehouse Stock In (shared Java `/api/warehouse-stock`, change ws1-warehouse-stock-in): the port team takes the
/// photo at the box. Two tabs: Stock in (the form) and Stored (the list, with Stock out). Opened from the side menu.
class WarehouseStockPage extends StatefulWidget {
  const WarehouseStockPage(
      {super.key, this.api, this.pickPhoto = pickWarehousePhoto, this.initialTab = 0, this.initialSearch = ''});

  /// A job number from the warehouse home search: the Stored tab opens already searched for it.
  final String initialSearch;

  /// For tests; the app uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;
  final WarehousePhotoPicker pickPhoto;

  /// The tab it opens on: 0 Stock in (the default), 1 Stored. The warehouse dashboard (role 700) opens either.
  final int initialTab;

  @override
  State<WarehouseStockPage> createState() => _WarehouseStockPageState();
}

class _WarehouseStockPageState extends State<WarehouseStockPage> with SingleTickerProviderStateMixin {
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab.clamp(0, 1));
  int _reload = 0;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _open(WarehouseStockItem item) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WarehouseStockDetailPage(
          id: item.id, item: item, api: _api, pickPhoto: widget.pickPhoto, onChanged: _changed)));

  void _changed() {
    if (mounted) setState(() => _reload++);
  }

  Future<void> _stockOut(WarehouseStockItem item) async {
    final result = await openWarehouseStockOut(context, item: item, api: _api, pickPhoto: widget.pickPhoto);
    if (result == null || !mounted) return;
    _changed();
    if (result.message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  void _saved(WarehouseStockItem item, {required bool showLabel}) {
    setState(() => _reload++);
    if (showLabel) _open(item);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: CustomGradientAppBar(
          title: 'Warehouse Stock In',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: MalevaThemeScope(
          child: Column(children: [
            Material(
              child: TabBar(
                controller: _tabs,
                tabs: const [
                  Tab(icon: Icon(Icons.add_a_photo_outlined), text: 'Stock in'),
                  Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Stored'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(controller: _tabs, children: [
                WarehouseStockForm(
                    api: _api, onSaved: _saved, pickPhoto: widget.pickPhoto, initialJob: widget.initialSearch),
                WarehouseStockList(
                    api: _api,
                    onOpen: _open,
                    onStockOut: _stockOut,
                    reloadToken: _reload,
                    initialSearch: widget.initialSearch),
              ]),
            ),
          ]),
        ),
      );
}
