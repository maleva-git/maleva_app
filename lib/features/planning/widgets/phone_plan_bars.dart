import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/planning/bloc/plan_cubit.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/plan_truck_use.dart';
import 'package:maleva/features/planning/data/planning_board_stops.dart';

/// "Wed 25 Nov", or "Wed 25 – Thu 26 Nov" for a FROM–TO range; '' with no FROM.
String planDaysLabel(String fromDate, String toDate) {
  DateTime? parse(String v) {
    final day = PlanningBoardStops.isoDay(v);
    return day == null ? null : DateTime.tryParse(day);
  }

  final from = parse(fromDate);
  if (from == null) return '';
  final to = parse(toDate);
  final f = DateFormat('EEE d MMM');
  if (to == null || !to.isAfter(from)) return f.format(from);
  final left = from.month == to.month ? DateFormat('EEE d').format(from) : f.format(from);
  return '$left – ${f.format(to)}';
}

/// The plan's day(s) at the top of the phone screen. ‹ › move a new plan's FROM and TO by a day
/// and search again; tapping the day opens Search & filters. A saved plan shows its days only.
class PlanDayBar extends StatelessWidget {
  const PlanDayBar({super.key, required this.state, required this.onOpenFilters});

  final PlanState state;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanCubit>();
    final mc = context.mc;
    final label = planDaysLabel(state.header.pickupFromDate, state.header.pickupToDate);
    final canShift = state.editId == 0 && state.access.canWrite && !state.searching;
    Widget arrow(IconData icon, String tip, int days) => SizedBox(
          width: 48,
          height: 48,
          child: IconButton.outlined(
            tooltip: tip,
            onPressed: canShift ? () => cubit.shiftDays(days) : null,
            icon: Icon(icon),
          ),
        );
    return Row(children: [
      if (state.editId == 0) ...[arrow(Icons.chevron_left, 'Day before', -1), const SizedBox(width: 8)],
      Expanded(
        child: Semantics(
          button: true,
          label: 'Plan days ${label.isEmpty ? 'not set' : label}, open search and filters',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onOpenFilters,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: mc.outline)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.calendar_today_outlined, size: 18, color: mc.muted),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(label.isEmpty ? 'Pick the plan days' : label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                if (state.searching) ...[
                  const SizedBox(width: 8),
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ]),
            ),
          ),
        ),
      ),
      if (state.editId == 0) ...[const SizedBox(width: 8), arrow(Icons.chevron_right, 'Next day', 1)],
    ]);
  }
}

/// "14/19 trucks used · 5 free" with a bar, as the web's truck summary.
class TrucksUsedBar extends StatelessWidget {
  const TrucksUsedBar({super.key, required this.use});

  final PlanTruckUse use;

  @override
  Widget build(BuildContext context) {
    if (use.fleetSize == 0) return const SizedBox.shrink();
    final mc = context.mc;
    return Semantics(
      label: '${use.fleetUsed} of ${use.fleetSize} trucks used, ${use.free.length} free',
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.local_shipping_outlined, size: 16, color: mc.muted),
            const SizedBox(width: 6),
            Text('${use.fleetUsed}/${use.fleetSize} trucks used', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('${use.free.length} free', style: TextStyle(fontSize: 14, color: mc.muted, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: use.percent / 100, minHeight: 6, backgroundColor: mc.surface2),
          ),
        ]),
      ),
    );
  }
}

/// All · To assign (no truck or driver) · Assigned · RTI as slim chips; a tap filters the list (the tiles' filter).
class PlanFilterChips extends StatelessWidget {
  const PlanFilterChips({super.key, required this.state});

  final PlanState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanCubit>();
    final mc = context.mc;
    Widget chip(TileFilter f, String label, int n, StatusTone? tone) {
      final selected = state.tile == f;
      final fg = tone == null ? null : mc.toneFg(tone);
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          selected: selected,
          showCheckmark: false,
          label: Text('$label $n', style: TextStyle(fontWeight: FontWeight.w700, color: selected ? null : fg)),
          backgroundColor: tone == null ? null : mc.toneBg(tone),
          onSelected: (_) => cubit.setTile(selected && f != TileFilter.all ? TileFilter.all : f),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip(TileFilter.all, 'All', state.rows.length, null),
        chip(TileFilter.unassigned, 'To assign', state.unassignedCount, StatusTone.warning),
        chip(TileFilter.assigned, 'Assigned', state.assignedCount, null),
        chip(TileFilter.inRti, 'RTI', state.inRtiCount, StatusTone.success),
      ]),
    );
  }
}
