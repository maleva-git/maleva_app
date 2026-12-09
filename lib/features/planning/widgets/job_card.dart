import 'package:flutter/material.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/models/fleet_options.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:maleva/features/planning/widgets/trip_picker.dart';

/// Green place beside ORIGIN: where the truck ended yesterday's plan, from the Truck Location
/// Board (the web's green pin). Show only; ORIGIN stays the job's origin (owner, 2026-11-24).
class StartPlaceChip extends StatelessWidget {
  const StartPlaceChip(this.place, {super.key});

  final String place;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        constraints: const BoxConstraints(maxWidth: 110),
        decoration: BoxDecoration(color: context.mc.toneBg(StatusTone.success), borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.place_outlined, size: 12, color: context.mc.toneFg(StatusTone.success)),
          const SizedBox(width: 2),
          Flexible(
              child: Text(place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.mc.toneFg(StatusTone.success)))),
        ]),
      );
}

/// The truck's and driver's expiry / leave state for a row (`TruckSelectCell` / `DriverSelectCell`).
ExpirySeverity truckSeverityOf(PlanState s, PlanLine r) {
  final t =
      s.trucks.where((t) => t.id == r.truckRefid).firstOrNull ?? s.trucks.where((t) => r.truckName.isNotEmpty && t.name == r.truckName).firstOrNull;
  return t == null ? ExpirySeverity.normal : t.expiry().severity;
}

ExpirySeverity driverSeverityOf(PlanState s, PlanLine r) {
  final d = s.drivers.where((d) => d.id == r.driverRefid).firstOrNull ??
      s.drivers.where((d) => r.driverName.isNotEmpty && d.name == r.driverName).firstOrNull;
  return d == null ? ExpirySeverity.normal : d.expiry().severity;
}

/// The colour of a truck / driver name: red when critical, purple / indigo for leave (PR4, PR5).
Color? severityText(BuildContext context, ExpirySeverity s) => switch (s) {
      ExpirySeverity.critical => context.mc.toneFg(StatusTone.danger),
      ExpirySeverity.leaveApproved => context.mc.toneFg(StatusTone.accent),
      ExpirySeverity.leavePending => context.mc.leavePending,
      _ => null,
    };

/// A truck or driver chip: just the icon when empty.
class AssignChip extends StatelessWidget {
  const AssignChip(
      {super.key, required this.icon, required this.value, this.color, this.onTap, this.compact = false, this.semantic = '', this.emptyLabel = ''});

  final IconData icon;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  final bool compact;
  final String semantic;

  /// Shown (amber) when [value] is empty, e.g. "Pick truck"; '' keeps just the icon.
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final empty = value.trim().isEmpty;
    final ask = empty && emptyLabel.isNotEmpty;
    final fg = ask ? mc.toneFg(StatusTone.warning) : (empty ? mc.muted : (color ?? context.cs.onSurface));
    final text = ask ? emptyLabel : value;
    final chip = Container(
      constraints: BoxConstraints(minHeight: compact ? 32 : 44),
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
      decoration: BoxDecoration(
        color: ask ? mc.toneBg(StatusTone.warning) : mc.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mc.outline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: compact ? 15 : 18, color: fg),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: compact ? 13 : 14, fontWeight: FontWeight.w700, color: fg)),
        ),
      ]),
    );
    if (onTap == null) return Semantics(label: '$semantic ${empty ? 'Unassigned' : value}', child: chip);
    return Semantics(
        button: true,
        label: '$semantic ${empty ? 'Unassigned' : value}',
        child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: chip));
  }
}

/// A job on the phone list: Job No, RTI and status; the route big (with the truck's start pin);
/// customer · load; P/D times; then wide Truck and Driver buttons (amber "Pick truck / driver"
/// and an amber left edge while one is missing). With [selecting], a checkbox leads.
class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.row,
    required this.state,
    required this.onTap,
    this.onLongPress,
    this.selecting = false,
    this.current = false,
    this.compact = false,
    this.onTruck,
    this.onDriver,
    this.onRti,
  });

  final PlanLine row;
  final PlanState state;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool current;
  final bool compact;
  final VoidCallback? onTruck;
  final VoidCallback? onDriver;
  final VoidCallback? onRti;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final changed = state.changedUids.contains(row.uid);
    final sameTruck = state.selected != null && state.selected!.uid != row.uid && state.sameTruckAs(state.selected!).any((r) => r.uid == row.uid);
    final needsAssign = PlanState.isUnassigned(row);
    final times = [
      if (row.sPickupDate.isNotEmpty) 'P ${Fmt.planningDateTime(row.sPickupDate)}',
      if (row.sDeliveryDate.isNotEmpty) 'D ${Fmt.planningDateTime(row.sDeliveryDate)}',
    ].join('  ·  ');
    const routeStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Flexible(child: Text(row.jobNo.isEmpty ? '—' : row.jobNo, style: TextStyle(fontSize: compact ? 14 : 15, fontWeight: FontWeight.w800))),
        if (changed) ...[
          const SizedBox(width: 6),
          Tooltip(
              message: 'Not saved',
              child: Container(width: 8, height: 8, decoration: BoxDecoration(color: mc.toneFg(StatusTone.warning), shape: BoxShape.circle))),
        ],
        const Spacer(),
        if (row.rtiNo.isNotEmpty) ...[RtiBadge(row.rtiNo, onTap: selecting ? null : onRti), const SizedBox(width: 6)],
        StatusPill(row.status),
      ]),
      const SizedBox(height: 6),
      // The route, big: ORIGIN (job's) + where yesterday's plan left the truck → DEST.
      Row(children: [
        Flexible(child: Text(row.origin.isEmpty ? '—' : row.origin, maxLines: 1, overflow: TextOverflow.ellipsis, style: routeStyle)),
        if (state.startPlaceOf(row) case final start?) StartPlaceChip(start.place),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward, size: 18, color: mc.muted)),
        Flexible(child: Text(row.destination.isEmpty ? '—' : row.destination, maxLines: 1, overflow: TextOverflow.ellipsis, style: routeStyle)),
      ]),
      const SizedBox(height: 4),
      Text([row.customerName, row.packageType.replaceAll(RegExp(r'/\s*$'), '').trim(), if (!compact && row.vesselName.isNotEmpty) row.vesselName]
              .where((t) => t.isNotEmpty)
              .join(' · '),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: mc.muted)),
      if (!compact && times.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 2), child: Text(times, style: TextStyle(fontSize: 13, color: mc.muted))),
      SizedBox(height: compact ? 8 : 10),
      // Two wide buttons a thumb can hit; the trip sits between them once a truck is picked.
      // Compact cards (narrow tablet list) wrap as before.
      if (compact)
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AssignChip(
              icon: Icons.local_shipping_outlined,
              value: row.truckName + (row.truckSize.isNotEmpty && row.truckName.isNotEmpty ? ' · ${row.truckSize}' : ''),
              color: severityText(context, truckSeverityOf(state, row)),
              onTap: selecting ? null : onTruck,
              compact: compact,
              semantic: 'Truck',
              emptyLabel: 'Pick truck',
            ),
            if (row.truckRefid > 0) TripPicker(row: row, canWrite: state.access.canWrite && !selecting, compact: true),
          AssignChip(
              icon: Icons.person_outline,
              value: row.driverLabel,
              color: severityText(context, driverSeverityOf(state, row)),
              onTap: selecting ? null : onDriver,
              compact: compact,
              semantic: 'Driver',
              emptyLabel: 'Pick driver',
            ),
        ])
      else
        Row(children: [
        Expanded(
          child: AssignChip(
            icon: Icons.local_shipping_outlined,
            value: row.truckName + (row.truckSize.isNotEmpty && row.truckName.isNotEmpty ? ' · ${row.truckSize}' : ''),
            color: severityText(context, truckSeverityOf(state, row)),
            onTap: selecting ? null : onTruck,
            compact: compact,
            semantic: 'Truck',
            emptyLabel: 'Pick truck',
          ),
        ),
        // fleet F4: the truck's trip (tap: 1 … 12 / no trip; the rows under it on the truck fill in)
        if (row.truckRefid > 0)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: TripPicker(row: row, canWrite: state.access.canWrite && !selecting, compact: true))
        else
          const SizedBox(width: 8),
        Expanded(
          child: AssignChip(
            icon: Icons.person_outline,
            value: row.driverLabel,
            color: severityText(context, driverSeverityOf(state, row)),
            onTap: selecting ? null : onDriver,
            compact: compact,
            semantic: 'Driver',
            emptyLabel: 'Pick driver',
          ),
        ),
      ]),
    ]);
    return Semantics(
      selected: row.print,
      child: Material(
        color: current ? mc.primarySoft : (sameTruck ? mc.primarySoft.withValues(alpha: 0.45) : cs.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: current || row.print ? cs.primary : mc.outline, width: current || row.print ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            // A job still to assign gets an amber edge on the left.
            decoration: needsAssign ? BoxDecoration(border: Border(left: BorderSide(color: mc.toneFg(StatusTone.warning), width: 4))) : null,
            padding: EdgeInsets.fromLTRB(selecting ? 4 : (needsAssign ? 10 : 14), 12, 14, 12),
            child: selecting
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Checkbox(value: row.print, onChanged: (_) => onTap(), semanticLabel: 'Select ${row.jobNo}'),
                    Expanded(child: body),
                  ])
                : body,
          ),
        ),
      ),
    );
  }
}
