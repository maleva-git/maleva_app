import 'package:flutter/material.dart';

import '../../../../core/colors/colors.dart' show Accent, accentBg, accentFg, kShadow;
import '../../../../core/theme/tokens.dart';
import '../models/day_range.dart';

/// The leader screens' colours, all from the app's colour code (`core/theme` tokens, `core/colors` accents).
abstract final class LeaderColors {
  static const page = AppTokens.surfacePage;
  static const card = AppTokens.surfaceCard;
  static const border = AppTokens.surfaceBorder;
  static const text = AppTokens.textPrimary;
  static const muted = AppTokens.textMuted;
  static const dim = AppTokens.textDim;
  static const brand = AppTokens.brandPrimary;
  static const brandLight = AppTokens.brandLight;
  static const onBrand = AppTokens.textOnDark;
  static const warn = AppTokens.statusWarning;
  static const ok = AppTokens.statusSuccess;
  static const danger = AppTokens.statusDanger;
  static const shadow = kShadow;
}

Color accent(Accent a) => accentFg[a]!;
Color accentLight(Accent a) => accentBg[a]!;

/// A white card with a title row (icon, title, optional right text) — the admin overview's card shape.
class LeaderCard extends StatelessWidget {
  const LeaderCard({super.key, required this.icon, required this.title, required this.child, this.trailing, this.tone = Accent.blue});

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;
  final Accent tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: LeaderColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LeaderColors.border),
        boxShadow: const [BoxShadow(color: LeaderColors.shadow, blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Row(children: [
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(color: accentLight(tone), borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 17, color: accent(tone)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: LeaderColors.text))),
            if (trailing != null) trailing!,
          ]),
        ),
        child,
      ]),
    );
  }
}

/// A KPI tile: label, big number, one line under it, an icon chip in the corner.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, required this.sub, required this.icon, required this.tone});

  final String label, value, sub;
  final IconData icon;
  final Accent tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LeaderColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LeaderColors.border),
        boxShadow: const [BoxShadow(color: LeaderColors.shadow, blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: LeaderColors.muted))),
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(color: accentLight(tone), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 16, color: accent(tone)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: LeaderColors.text, height: 1.1)),
        const SizedBox(height: 2),
        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: LeaderColors.muted)),
      ]),
    );
  }
}

/// Today / This week / This month / Last month chips and a "Pick days" chip that opens the date range picker.
class RangeBar extends StatelessWidget {
  const RangeBar({super.key, required this.value, required this.onChanged, this.clock});

  final DayRange value;
  final ValueChanged<DayRange> onChanged;
  final DateTime Function()? clock;

  static const _labels = {
    RangePreset.today: 'Today',
    RangePreset.week: 'This week',
    RangePreset.month: 'This month',
    RangePreset.lastMonth: 'Last month',
  };

  @override
  Widget build(BuildContext context) {
    final now = (clock ?? DateTime.now)();
    final on = value.presetOn(now);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final e in _labels.entries) _chip(e.value, on == e.key, () => onChanged(DayRange.preset(e.key, now))),
          _chip(on == RangePreset.custom ? value.label : 'Pick days', on == RangePreset.custom, () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(now.year + 1, 12, 31),
              initialDateRange: DateTimeRange(start: value.from, end: value.to),
            );
            if (picked != null) onChanged(DayRange(picked.start, picked.end));
          }, icon: Icons.date_range),
        ]),
      ),
      const SizedBox(height: 6),
      Text(value.label, style: const TextStyle(fontSize: 12, color: LeaderColors.muted, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _chip(String text, bool selected, VoidCallback onTap, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: selected ? LeaderColors.brand : LeaderColors.card,
          shape: StadiumBorder(side: BorderSide(color: selected ? LeaderColors.brand : LeaderColors.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 15, color: selected ? LeaderColors.onBrand : LeaderColors.brand), const SizedBox(width: 5)],
                Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? LeaderColors.onBrand : LeaderColors.text)),
              ]),
            ),
          ),
        ),
      );
}

/// A small number with its label (in person / agent rows); amber when [warn] and above zero, grey at zero.
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.label, required this.value, this.warn = false});

  final String label;
  final int value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final color = value == 0 ? LeaderColors.dim : warn ? LeaderColors.warn : LeaderColors.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: value > 0 && warn ? LeaderColors.warn.withValues(alpha: 0.10) : LeaderColors.page,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$value', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
        Text(label, style: const TextStyle(fontSize: 10, color: LeaderColors.muted, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Loading / error line under the range bar.
class LoadLine extends StatelessWidget {
  const LoadLine({super.key, required this.loading, this.error});

  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: LeaderColors.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
        child: Text(error!, style: const TextStyle(color: LeaderColors.danger, fontWeight: FontWeight.w600)),
      );
    }
    return SizedBox(height: 3, child: loading ? const LinearProgressIndicator(minHeight: 3, color: LeaderColors.brand) : null);
  }
}
