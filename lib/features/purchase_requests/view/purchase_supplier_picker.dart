import 'package:flutter/material.dart';
import 'package:maleva/core/ui/premium.dart';

import '../purchase_request_text.dart';

/// The answer of [pickPurchaseSupplier]: a name, or "clear the field".
class PurchaseSupplierChoice {
  const PurchaseSupplierChoice(this.name);

  /// Empty = no supplier.
  final String name;
}

/// The supplier of an item, from the Supplier Master (search by name). It is optional: "No supplier" clears it, and
/// a shop that is not in the master can be typed and used as it is. Null when the person backs out.
Future<PurchaseSupplierChoice?> pickPurchaseSupplier(BuildContext context,
        {required List<String> suppliers, required String selected}) =>
    showModalBottomSheet<PurchaseSupplierChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _SupplierSheet(suppliers: suppliers, selected: selected),
    );

class _SupplierSheet extends StatefulWidget {
  const _SupplierSheet({required this.suppliers, required this.selected});

  final List<String> suppliers;
  final String selected;

  @override
  State<_SupplierSheet> createState() => _SupplierSheetState();
}

class _SupplierSheetState extends State<_SupplierSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = purchaseSupplierMatches(widget.suppliers, _query);
    final typed = _query.trim();
    final typedIsNew = typed.isNotEmpty && !widget.suppliers.any((s) => s.toLowerCase() == typed.toLowerCase());
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Vendor / supplier', style: Px.title),
                Text('Optional. Choose from the Supplier Master.', style: Px.small),
                const SizedBox(height: 10),
                TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search supplier',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: Px.soft,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: ListView(children: [
                ListTile(
                  leading: const Icon(Icons.block_outlined, color: Px.sub),
                  title: Text('No supplier', style: Px.t(14, weight: FontWeight.w600, color: Px.sub)),
                  onTap: () => Navigator.pop(context, const PurchaseSupplierChoice('')),
                ),
                if (typedIsNew)
                  ListTile(
                    leading: const Icon(Icons.edit_outlined, color: Px.brand),
                    title: Text('Use "$typed"', style: Px.t(14, weight: FontWeight.w700, color: Px.brand)),
                    subtitle: Text('Not in the Supplier Master', style: Px.small),
                    onTap: () => Navigator.pop(context, PurchaseSupplierChoice(typed)),
                  ),
                if (widget.suppliers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('The supplier list could not be loaded. You can type the name above.', style: Px.small),
                  ),
                for (final name in found)
                  ListTile(
                    leading: const Icon(Icons.storefront_outlined, color: Px.brand),
                    title: Text(name, style: Px.t(14, weight: FontWeight.w600)),
                    trailing: name == widget.selected ? const Icon(Icons.check_rounded, color: Px.green) : null,
                    onTap: () => Navigator.pop(context, PurchaseSupplierChoice(name)),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
