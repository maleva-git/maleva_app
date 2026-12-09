import 'package:flutter/material.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/plan_truck_use.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:maleva/features/planning/widgets/assign_picker.dart';
import 'package:maleva/features/planning/widgets/job_card.dart';

/// One truck's jobs on the plan, in trip then pickup order.
class TruckLane {
  const TruckLane({required this.truckRefId, required this.truckName, required this.jobs});

  final int truckRefId;
  final String truckName;
  final List<PlanLine> jobs;

  String get truckSize => jobs.map((j) => j.truckSize.trim()).firstWhere((s) => s.isNotEmpty, orElse: () => '');

  /// The drivers on this truck's jobs ('' when none picked yet).
  String get drivers => {for (final j in jobs) if (j.driverName.trim().isNotEmpty) j.driverLabel}.join(', ');

  /// [rows] grouped by truck: jobs with no truck first (truckRefId 0), then trucks by their first
  /// pickup. A read-only grouping of the same rows; nothing changes order on the plan.
  static List<TruckLane> group(List<PlanLine> rows) {
    final byTruck = <int, List<PlanLine>>{};
    for (final r in rows) {
      byTruck.putIfAbsent(r.truckRefid > 0 ? r.truckRefid : 0, () => []).add(r);
    }
    int byTrip(PlanLine a, PlanLine b) {
      final ta = a.tripNo > 0 ? a.tripNo : 99;
      final tb = b.tripNo > 0 ? b.tripNo : 99;
      return ta != tb ? ta.compareTo(tb) : a.sPickupDate.compareTo(b.sPickupDate);
    }

    final lanes = [
      for (final e in byTruck.entries)
        TruckLane(
          truckRefId: e.key,
          truckName: e.key == 0 ? '' : e.value.map((j) => j.truckName.trim()).firstWhere((n) => n.isNotEmpty, orElse: () => 'Truck ${e.key}'),
          jobs: [...e.value]..sort(byTrip),
        ),
    ];
    lanes.sort((a, b) {
      if ((a.truckRefId == 0) != (b.truckRefId == 0)) return a.truckRefId == 0 ? -1 : 1;
      final first = a.jobs.first.sPickupDate.compareTo(b.jobs.first.sPickupDate);
      return first != 0 ? first : a.truckName.compareTo(b.truckName);
    });
    return lanes;
  }
}

/// "By truck" on the phone: the jobs still without a truck (amber, open), one card per truck with
/// its driver, start place and jobs, then the free trucks. Tapping a job opens it.
class PhoneByTruckSliver extends StatelessWidget {
  const PhoneByTruckSliver({super.key, required this.state, required this.rows, required this.onOpenJob, required this.selecting});

  final PlanState state;
  final List<PlanLine> rows;
  final void Function(PlanLine row) onOpenJob;
  final bool selecting;

  @override
  Widget build(BuildContext context) {
    final lanes = TruckLane.group(rows);
    final use = PlanTruckUse.of(state.rows, state.trucks);
    return SliverList.list(children: [
      for (final lane in lanes)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: lane.truckRefId == 0 ? _NoTruckCard(lane: lane, state: state, onOpenJob: onOpenJob) : _TruckCard(lane: lane, state: state, onOpenJob: onOpenJob),
        ),
      if (use.free.isNotEmpty) _FreeTrucksCard(use: use),
    ]);
  }
}

class _NoTruckCard extends StatelessWidget {
  const _NoTruckCard({required this.lane, required this.state, required this.onOpenJob});

  final TruckLane lane;
  final PlanState state;
  final void Function(PlanLine row) onOpenJob;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final fg = mc.toneFg(StatusTone.warning);
    final canWrite = state.access.canWrite;
    return Material(
      color: mc.toneBg(StatusTone.warning),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: fg,
        collapsedIconColor: fg,
        leading: Icon(Icons.warning_amber_rounded, color: fg),
        title: Text('No truck yet · ${lane.jobs.length} ${lane.jobs.length == 1 ? 'job' : 'jobs'}',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        children: [
          for (final r in lane.jobs)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: JobCard(
                row: r,
                state: state,
                compact: true,
                onTap: () => onOpenJob(r),
                onTruck: canWrite ? () => AssignPicker.truck(context, {r.uid}) : null,
                onDriver: canWrite ? () => AssignPicker.driver(context, {r.uid}) : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _TruckCard extends StatelessWidget {
  const _TruckCard({required this.lane, required this.state, required this.onOpenJob});

  final TruckLane lane;
  final PlanState state;
  final void Function(PlanLine row) onOpenJob;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final start = state.startPlaces[lane.truckRefId];
    final drivers = lane.drivers;
    final canWrite = state.access.canWrite;
    final truckColor = severityText(context, truckSeverityOf(state, lane.jobs.first));
    return Material(
      color: cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: mc.outline)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.local_shipping_outlined, size: 20, color: truckColor ?? cs.onSurface),
            const SizedBox(width: 8),
            Flexible(child: Text(lane.truckName, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: truckColor))),
            if (lane.truckSize.isNotEmpty) ...[
              const SizedBox(width: 8),
              Flexible(child: Text(lane.truckSize, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: mc.muted))),
            ],
            const Spacer(),
            StatusPill('${lane.jobs.length} ${lane.jobs.length == 1 ? 'job' : 'jobs'}', tone: StatusTone.neutral),
          ]),
          const SizedBox(height: 6),
          // Driver for the whole truck: one tap sets it on every job of this truck.
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: canWrite ? () => AssignPicker.driver(context, {for (final j in lane.jobs) j.uid}) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.person_outline, size: 18, color: drivers.isEmpty ? mc.toneFg(StatusTone.warning) : mc.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(drivers.isEmpty ? 'Pick driver' : drivers,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: drivers.isEmpty ? mc.toneFg(StatusTone.warning) : null)),
                ),
                if (start != null) ...[
                  const SizedBox(width: 8),
                  Text('starts at', style: TextStyle(fontSize: 13, color: mc.muted)),
                  StartPlaceChip(start.place),
                ],
              ]),
            ),
          ),
          Divider(height: 14, color: mc.outline),
          for (final j in lane.jobs) _LaneJob(row: j, onTap: () => onOpenJob(j)),
        ]),
      ),
    );
  }
}

/// One job line in a truck card: trip, route, pickup time; tap opens the job.
class _LaneJob extends StatelessWidget {
  const _LaneJob({required this.row, required this.onTap});

  final PlanLine row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final time = Fmt.planningDateTime(row.sPickupDate).split(' ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(children: [
          SizedBox(
            width: 30,
            child: Text(row.tripNo > 0 ? 'T${row.tripNo}' : '—', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: mc.muted)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${row.origin} → ${row.destination}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text([row.jobNo, row.customerName].where((t) => t.isNotEmpty).join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: mc.muted)),
            ]),
          ),
          if (row.rtiNo.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.receipt_long_outlined, size: 16, color: mc.toneFg(StatusTone.success))),
          const SizedBox(width: 8),
          Text(time.length > 1 ? time.last : '', style: TextStyle(fontSize: 13, color: mc.muted, fontWeight: FontWeight.w600)),
          Icon(Icons.chevron_right, size: 18, color: mc.faint),
        ]),
      ),
    );
  }
}

class _FreeTrucksCard extends StatelessWidget {
  const _FreeTrucksCard({required this.use});

  final PlanTruckUse use;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Material(
      color: context.cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: mc.outline)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.local_shipping_outlined, color: mc.muted),
        title: Text('${use.free.length} free ${use.free.length == 1 ? 'truck' : 'trucks'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedAlignment: Alignment.centerLeft,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in use.free)
              StatusPill(
                PlanTruckUse.offRoad(t) == null ? t.name : '${t.name} · ${PlanTruckUse.offRoad(t)!.toLowerCase()}',
                tone: PlanTruckUse.offRoad(t) == null ? StatusTone.neutral : StatusTone.warning,
              ),
          ]),
        ],
      ),
    );
  }
}
