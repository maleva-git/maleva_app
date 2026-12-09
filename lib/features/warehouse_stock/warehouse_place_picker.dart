import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// The place list in a bottom sheet with a search box (Stock Out "Delivered to", owner 2026-11-17). Finds a place by
/// its other spellings too. Pops the chosen [WarehousePlace].
class WarehousePlacePicker extends StatefulWidget {
  const WarehousePlacePicker({super.key, required this.places});

  final List<WarehousePlace> places;

  @override
  State<WarehousePlacePicker> createState() => _WarehousePlacePickerState();
}

class _WarehousePlacePickerState extends State<WarehousePlacePicker> {
  String _text = '';

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final shown = widget.places.where((p) => p.matches(_text)).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                key: const Key('wso-place-search'),
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Find a place',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _text = v),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                            widget.places.isEmpty
                                ? 'The place list is empty. Add places in Location master.'
                                : 'No place found. Try another spelling.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: mc.muted)),
                      ),
                    )
                  : ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => ListTile(
                        key: ValueKey('wso-place-${shown[i].id}'),
                        leading: const Icon(Icons.place_outlined),
                        title: Text(shown[i].name),
                        onTap: () => Navigator.of(context).pop(shown[i]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
