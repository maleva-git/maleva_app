import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/features/dashboard/admin_dashboard/overview/view/overview_widgets.dart';

/// The web CEO page's look on the phone (change `ceo-dashboard-web-look`, owner 2026-11-06): the soft page
/// background, the white command bar, white cards with a thin colour bar beside the title, slate text.
/// Colours are the web's Tailwind slate / indigo / emerald / amber values.
abstract final class CeoLook {
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);
  static const slate900 = Color(0xFF0F172A);
  static const indigo800 = Color(0xFF3730A3);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber300 = Color(0xFFFCD34D);
  static const amber500 = Color(0xFFF59E0B);
  static const amber800 = Color(0xFF92400E);
  static const amber950 = Color(0xFF451A03);

  /// Web `bg-gradient-to-br from-indigo-50/60 via-slate-50 to-emerald-50/50`.
  static const pageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF0F1FE), slate50, Color(0xFFF2FCF7)],
  );

  /// The CEO tabs' active button: web `from-slate-800 via-indigo-800 to-slate-900`.
  static const ceoTabGradient = LinearGradient(colors: [slate800, indigo800, slate900]);

  /// Web card shadow `0 1px 2px rgba(15,23,42,.04), 0 8px 24px -12px rgba(15,23,42,.12)`.
  static final cardShadow = [
    BoxShadow(color: slate900.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1)),
    BoxShadow(color: slate900.withValues(alpha: 0.10), blurRadius: 18, spreadRadius: -8, offset: const Offset(0, 8)),
  ];

  /// A white rounded card with the web border and shadow.
  static BoxDecoration card({double radius = 16}) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: slate200.withValues(alpha: 0.8)),
        boxShadow: cardShadow,
      );
}

/// The page background of the CEO screen (web gradient).
class CeoPageBackground extends StatelessWidget {
  const CeoPageBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      DecoratedBox(decoration: const BoxDecoration(gradient: CeoLook.pageGradient), child: child);
}

/// A CEO report card as the web `SectionCard`: white, a thin colour bar beside the title, the line under it, an
/// optional switch and "Open" link. Same inputs as the Overview's `AccentPanel`, which the Admin dashboard keeps.
class CeoPanel extends StatelessWidget {
  const CeoPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.child,
    this.subtitle,
    this.action,
    this.onOpen,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final PanelAccent accent;
  final Widget child;

  /// A switch shown under the title.
  final Widget? action;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: CeoLook.card(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 4,
              height: 16,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(color: accent.end, borderRadius: BorderRadius.circular(999)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 15, color: accent.strong),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium(color: CeoLook.slate800, fontWeight: FontWeight.w700)),
                  ),
                ]),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.badgeText(color: CeoLook.slate500, fontWeight: FontWeight.w500)),
                  ),
              ]),
            ),
            if (onOpen != null) OpenLink(onTap: onOpen!, color: accent.strong),
          ]),
          if (action != null) ...[const SizedBox(height: 10), action!],
          const SizedBox(height: 10),
          child,
        ]),
      );
}

/// The small "CEO" badge of the web CEO tabs.
class CeoBadge extends StatelessWidget {
  const CeoBadge({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: active ? CeoLook.amber300 : CeoLook.amber100,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text('CEO',
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
              color: active ? CeoLook.amber950 : CeoLook.amber800,
            )),
      );
}
