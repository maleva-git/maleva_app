import 'package:flutter/material.dart';
import 'package:maleva/core/colors/colors.dart' as colour;

// The sale order form's tab bar (owner 2026-12-05: "better and good look, UX is very important"). Each tab is an
// icon over a short name, all tabs the same width so they fit a phone without scrolling, a soft pill behind the open
// tab, and a small badge on the icon: a green tick when the tab is filled, red when something there stops the save,
// orange when something there should be checked.

/// The badge on a tab's icon.
enum TabMark { none, done, check, fix }

class SaleOrderTabItem {
  const SaleOrderTabItem(this.label, this.icon, {this.mark = TabMark.none});

  final String label;
  final IconData icon;
  final TabMark mark;
}

class SaleOrderTabBar extends StatelessWidget implements PreferredSizeWidget {
  const SaleOrderTabBar({super.key, required this.controller, required this.items, this.onTap});

  final TabController controller;
  final List<SaleOrderTabItem> items;
  final ValueChanged<int>? onTap;

  static const double height = 68;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: colour.border)),
        boxShadow: [BoxShadow(color: Color(0x0F1555F3), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: TabBar(
        key: const Key('sale-order-tabs'),
        controller: controller,
        onTap: onTap,
        isScrollable: false,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: colour.brandLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colour.brand.withValues(alpha: 0.25)),
        ),
        splashBorderRadius: BorderRadius.circular(14),
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        labelColor: colour.brand,
        unselectedLabelColor: colour.textSub,
        labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.1),
        unselectedLabelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, letterSpacing: 0.1),
        tabs: [
          for (final item in items)
            Tab(
              height: 56,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _IconWithMark(icon: item.icon, mark: item.mark),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, child: Text(item.label, maxLines: 1)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _IconWithMark extends StatelessWidget {
  const _IconWithMark({required this.icon, required this.mark});

  final IconData icon;
  final TabMark mark;

  @override
  Widget build(BuildContext context) {
    final badge = switch (mark) {
      TabMark.none => null,
      TabMark.done => _badge(colour.green, const Icon(Icons.check_rounded, size: 9, color: Colors.white), 13),
      TabMark.fix => _badge(colour.red, null, 10),
      TabMark.check => _badge(Colors.orange.shade700, null, 10),
    };
    return SizedBox(
      width: 34,
      height: 24,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Icon(icon, size: 22),
        if (badge != null) Positioned(top: -3, right: 0, child: badge),
      ]),
    );
  }

  Widget _badge(Color color, Widget? child, double size) => Container(
        key: ValueKey('tab-mark-${mark.name}'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        alignment: Alignment.center,
        child: child,
      );
}
