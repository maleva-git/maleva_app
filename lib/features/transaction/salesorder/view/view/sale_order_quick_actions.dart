import 'package:flutter/material.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/features/transaction/salesorder/add/view/salesorderadd_tab.dart';
import 'package:maleva/features/transaction/salesorder/view/view/salesorderview_tab.dart';

// One tap to start a sale order from the CS home (owner 2026-12-05: "make it easy to open, just click"). Before, CS
// went menu -> Sales Order -> +. "New sale order" opens the form at once; "Sale orders" opens the list.
class SaleOrderQuickActions extends StatelessWidget {
  const SaleOrderQuickActions({super.key, required this.isTablet});

  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    final height = isTablet ? 54.0 : 48.0;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return Padding(
      padding: EdgeInsets.fromLTRB(isTablet ? 20 : 12, 10, isTablet ? 20 : 12, 0),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: FilledButton.icon(
            key: const Key('home-new-sale-order'),
            style: FilledButton.styleFrom(
              backgroundColor: colour.brand,
              minimumSize: Size.fromHeight(height),
              shape: shape,
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalesOrdersAdd())),
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: const Text('New sale order'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            key: const Key('home-sale-orders'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colour.brand,
              side: BorderSide(color: colour.brand.withValues(alpha: 0.4)),
              minimumSize: Size.fromHeight(height),
              shape: shape,
              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SaleOrderView())),
            icon: const Icon(Icons.list_alt_rounded),
            label: const Text('Sale orders'),
          ),
        ),
      ]),
    );
  }
}
