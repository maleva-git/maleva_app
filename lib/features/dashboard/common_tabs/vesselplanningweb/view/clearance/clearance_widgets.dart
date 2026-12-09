import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';

import '../../models/clearance_rules.dart';
import '../../models/vesselplanningweb_model.dart';
import 'copy_name.dart';

/// The pieces of the Cargo Clearance phone screen (OpenSpec change cargo-clearance-phone-view). They only draw:
/// what to show comes from `models/clearance_rules.dart`.

/// Times and counts line up in columns.
const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

/// Loading is blue, the off vessel violet, a changed time amber (never red), as on the web.
StatusTone sideTone(ClearanceSide side) => side == ClearanceSide.off ? StatusTone.accent : StatusTone.info;

String sideLabel(ClearanceSide side) => switch (side) {
      ClearanceSide.loading => 'Loading',
      ClearanceSide.off => 'Offload',
      ClearanceSide.none => '',
    };

/// The side to show for a job in the flat plan-order list: its loading vessel if it has one, else its off vessel.
ClearanceSide mainSide(VesselPlanningWebModel job) => job.loadingvesselname.trim().isNotEmpty
    ? ClearanceSide.loading
    : job.offvesselname.trim().isNotEmpty
        ? ClearanceSide.off
        : ClearanceSide.none;

/// The job's Vessel Status for the vessel a row is shown under (change sale-order-vessel-status); empty for none.
String vesselStatusOf(VesselPlanningWebModel job, ClearanceSide side) => switch (side) {
      ClearanceSide.loading => job.lVesselStatus.trim(),
      ClearanceSide.off => job.oVesselStatus.trim(),
      ClearanceSide.none => '',
    };

/// Vessel Status is teal on the web; the app's success tone is the nearest.
const StatusTone vesselStatusTone = StatusTone.success;

/// Today, Tomorrow, 3 days, This week: one tap searches those days.
class ClearanceDayChips extends StatelessWidget {
  const ClearanceDayChips({super.key, required this.active, required this.onPick});

  final QuickDay? active;
  final ValueChanged<QuickDay> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(children: [
          for (final day in QuickDay.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(quickDayLabels[day]!),
                selected: active == day,
                showCheckmark: false,
                onSelected: (_) => onPick(day),
              ),
            ),
        ]),
      );
}

/// Jobs, Vessels, ETA changed. The last one filters the list when tapped.
class ClearanceTiles extends StatelessWidget {
  const ClearanceTiles({
    super.key,
    required this.jobs,
    required this.vessels,
    required this.changed,
    required this.changedOnly,
    required this.onToggleChanged,
  });

  final int jobs;
  final int vessels;
  final int changed;
  final bool changedOnly;
  final VoidCallback onToggleChanged;

  @override
  Widget build(BuildContext context) {
    final amber = context.mc.toneFg(StatusTone.warning);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(children: [
        Expanded(child: _Tile(value: jobs, label: 'Jobs')),
        const SizedBox(width: 8),
        Expanded(child: _Tile(value: vessels, label: 'Vessels')),
        const SizedBox(width: 8),
        Expanded(
          child: _Tile(
            value: changed,
            label: 'ETA changed',
            color: changed > 0 ? amber : null,
            selected: changedOnly,
            onTap: changed > 0 || changedOnly ? onToggleChanged : null,
            hint: changedOnly ? 'Showing only jobs with a changed vessel time. Tap to show all.' : 'Tap to show only these jobs.',
          ),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label, this.color, this.selected = false, this.onTap, this.hint});

  final int value;
  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback? onTap;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final accent = color ?? context.cs.onSurface;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: '$value $label',
      hint: onTap == null ? null : hint,
      excludeSemantics: true,
      child: Material(
        color: selected ? mc.toneBg(StatusTone.warning) : mc.surface2,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: selected ? Border.all(color: accent, width: 1.5) : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('$value',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: accent, fontFeatures: _tabular)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: mc.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Filter, All ports and one chip per port with its job count, then the view switch.
class ClearanceChipRow extends StatelessWidget {
  const ClearanceChipRow({
    super.key,
    required this.filterOpen,
    required this.onFilter,
    required this.ports,
    required this.portKey,
    required this.onPort,
    required this.byVessel,
    required this.onByVessel,
  });

  final bool filterOpen;
  final VoidCallback onFilter;
  final List<PortCount> ports;
  final String? portKey;
  final ValueChanged<String?> onPort;
  final bool byVessel;
  final ValueChanged<bool> onByVessel;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(children: [
          FilterChip(
            avatar: Icon(filterOpen ? Icons.expand_less_rounded : Icons.tune_rounded, size: 18),
            label: const Text('Filter'),
            selected: filterOpen,
            showCheckmark: false,
            onSelected: (_) => onFilter(),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(byVessel ? 'By vessel' : 'Plan order'),
            avatar: Icon(byVessel ? Icons.directions_boat_outlined : Icons.format_list_numbered_rounded, size: 18),
            selected: false,
            showCheckmark: false,
            tooltip: byVessel ? 'Showing jobs under each vessel. Tap for the plan order.' : 'Showing the plan order. Tap for jobs under each vessel.',
            onSelected: (_) => onByVessel(!byVessel),
          ),
          if (ports.length > 1) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('All ports'),
              selected: portKey == null,
              showCheckmark: false,
              onSelected: (_) => onPort(null),
            ),
            for (final port in ports)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  label: Text('${port.name}  ${port.jobs}'),
                  selected: portKey == port.key,
                  showCheckmark: false,
                  onSelected: (_) => onPort(portKey == port.key ? null : port.key),
                ),
              ),
          ],
        ]),
      );
}

/// The thin line that marks the current time between two vessels.
class ClearanceNowLine extends StatelessWidget {
  const ClearanceNowLine({super.key, required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final color = context.cs.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: [
        Expanded(child: Divider(color: color, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('Now ${clockText(now)}',
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w700, fontFeatures: _tabular)),
        ),
        Expanded(child: Divider(color: color, height: 1)),
      ]),
    );
  }
}

/// A vessel's heading: its time first, then its name, its other times and its job count. With a changed time it
/// says the port's time in amber and what it was.
class ClearanceVesselHeader extends StatelessWidget {
  const ClearanceVesselHeader({
    super.key,
    required this.group,
    required this.today,
    this.change,
    this.isNext = false,
  });

  final VesselGroup group;
  final DateTime today;
  final ChangeText? change;

  /// The first vessel still to come today: an accent bar on its left.
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final text = Theme.of(context).textTheme;
    final amber = mc.toneFg(StatusTone.warning);
    final dimmed = group.allDone;
    final time = group.time;
    final lead = change != null && change!.what == 'ETA' ? change!.headline : (time == null ? '--:--' : timeOn(time, today));
    final leadLabel = group.eta != null || change != null ? 'ETA' : (group.etb != null ? 'ETB' : '');
    final others = [
      if (group.eta != null && group.etb != null) 'ETB ${timeOn(group.etb!, today)}',
      if (group.etd != null) 'ETD ${timeOn(group.etd!, today)}',
    ].join(' · ');
    final count = '${group.jobs} job${group.jobs == 1 ? '' : 's'}';

    return Semantics(
      header: true,
      label: '${group.name}, $leadLabel $lead, $count${change == null ? '' : ', ${change!.sentence}'}${dimmed ? ', all done' : ''}',
      excludeSemantics: true,
      child: Material(
        color: mc.surface2,
        child: Opacity(
          opacity: dimmed ? 0.6 : 1,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: mc.outline),
                bottom: BorderSide(color: mc.outline),
                left: BorderSide(color: isNext ? cs.primary : Colors.transparent, width: 3),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(13, 8, 16, 8),
            child: Row(children: [
              SizedBox(
                width: 78,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(lead,
                        maxLines: 1,
                        style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: change != null ? amber : cs.onSurface,
                            fontFeatures: _tabular)),
                  ),
                  if (leadLabel.isNotEmpty) Text(leadLabel, style: text.labelSmall?.copyWith(color: mc.faint)),
                ]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  // a tap on the name copies it
                  CopyName(
                      copy: group.name,
                      label: group.name,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (change != null)
                    Row(children: [
                      Icon(Icons.warning_amber_rounded, size: 14, color: amber),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(change!.detail.isEmpty ? '${change!.what} changed' : change!.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall
                                ?.copyWith(color: amber, fontWeight: FontWeight.w600, fontFeatures: _tabular)),
                      ),
                    ])
                  else if (others.isNotEmpty)
                    Text(others,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: mc.muted, fontFeatures: _tabular)),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: cs.surface, borderRadius: BorderRadius.circular(999), border: Border.all(color: mc.outline)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (dimmed) ...[Icon(Icons.check_rounded, size: 14, color: mc.muted), const SizedBox(width: 3)],
                  Text(dimmed ? '$count done' : count,
                      style: text.labelSmall?.copyWith(fontWeight: FontWeight.w600, fontFeatures: _tabular)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One job, the same shape for every job: tick, job number, customer, port and person in charge; on the right the
/// work at this vessel and the status as a dot with its word. A vessel-to-vessel job says its other vessel on the
/// third line.
class ClearanceJobRow extends StatelessWidget {
  const ClearanceJobRow({
    super.key,
    required this.job,
    required this.side,
    this.other = '',
    this.changed = false,
    required this.onTap,
    required this.onTick,
    this.dragHandle,
  });

  final VesselPlanningWebModel job;
  final ClearanceSide side;
  final String other;

  /// The port changed this job's vessel time on this side.
  final bool changed;
  final VoidCallback onTap;
  final ValueChanged<bool> onTick;

  /// Plan order view: the grip that drags the job to another place.
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final text = Theme.of(context).textTheme;
    final amber = mc.toneFg(StatusTone.warning);
    final tone = sideTone(side);
    final statusTone = statusToneOf(job.jobStatus);
    final port = mainPort(job);
    final vesselStatus = vesselStatusOf(job, side);
    final third = other.isNotEmpty
        ? other
        : [if (port.isNotEmpty) port, if (job.picName.trim().isNotEmpty) job.picName.trim()].join(' · ');

    return Material(
      color: cs.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: mc.outline, width: 0.5))),
          padding: const EdgeInsets.only(left: 4, right: 12),
          child: Row(children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Checkbox(
                value: job.isChecked,
                onChanged: (value) => onTick(value ?? false),
                semanticLabel: 'Add job ${job.jobNo} to the plan',
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(job.jobNo.isEmpty ? '#${job.saleOrderMasterRefId}' : job.jobNo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, fontFeatures: _tabular)),
                  const SizedBox(height: 2),
                  Text(job.customerName.isEmpty ? job.jobName : job.customerName,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: mc.muted)),
                  if (third.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(children: [
                      if (other.isNotEmpty) ...[
                        Icon(Icons.swap_vert_rounded, size: 14, color: cs.primary),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(third,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                                color: other.isNotEmpty ? cs.primary : mc.faint,
                                fontWeight: other.isNotEmpty ? FontWeight.w600 : null,
                                fontFeatures: _tabular)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 124),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                if (side != ClearanceSide.none)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(6)),
                    child: Text(sideLabel(side),
                        style: text.labelSmall?.copyWith(color: mc.toneFg(tone), fontWeight: FontWeight.w700)),
                  ),
                if (vesselStatus.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(vesselStatus,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall
                            ?.copyWith(color: mc.toneFg(vesselStatusTone), fontWeight: FontWeight.w700)),
                  ),
                const SizedBox(height: 4),
                if (changed)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.warning_amber_rounded, size: 14, color: amber),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text('ETA changed',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(color: amber, fontWeight: FontWeight.w700)),
                    ),
                  ])
                else if (job.jobStatus.trim().isNotEmpty)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: mc.toneFg(statusTone), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(job.jobStatus.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(color: mc.muted, fontWeight: FontWeight.w600)),
                    ),
                  ]),
              ]),
            ),
            if (dragHandle != null) dragHandle!,
          ]),
        ),
      ),
    );
  }
}

/// The bottom bar: how many jobs are ticked, and Save plan where the thumb reaches.
class ClearanceSaveBar extends StatelessWidget {
  const ClearanceSaveBar({super.key, required this.ticked, required this.total, required this.busy, required this.onSave});

  final int ticked;
  final int total;
  final bool busy;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    return Material(
      color: context.cs.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: mc.outline))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('$ticked ticked',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, fontFeatures: _tabular)),
                  Text('of $total job${total == 1 ? '' : 's'}', style: text.bodySmall?.copyWith(color: mc.muted)),
                ]),
              ),
              FilledButton.icon(
                onPressed: busy || ticked == 0 ? null : onSave,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(busy ? 'Saving...' : 'Save plan'),
                style: FilledButton.styleFrom(minimumSize: const Size(148, 48)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
