import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_models.dart';

import '../../models/clearance_rules.dart';
import '../../models/vesselplanningweb_model.dart';
import 'clearance_widgets.dart';
import 'copy_name.dart';

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

/// The job's sheet: what the port changed, both vessels with their times, then the job's details, and Update at
/// the bottom for a user who may edit. Opened by tapping a job; it shows, it does not save.
Future<void> showClearanceJobSheet(
  BuildContext context, {
  required VesselPlanningWebModel job,
  required ClearanceSide side,
  required List<EtaCheck> changes,
  required DateTime today,
  required String loadingVessel,
  VoidCallback? onUpdate,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => Theme(
        data: Theme.of(context),
        child: ClearanceJobSheet(
          job: job,
          side: side,
          changes: changes,
          today: today,
          loadingVessel: loadingVessel,
          onUpdate: onUpdate == null
              ? null
              : () {
                  Navigator.pop(sheet);
                  onUpdate();
                },
        ),
      ),
    );

class ClearanceJobSheet extends StatelessWidget {
  const ClearanceJobSheet({
    super.key,
    required this.job,
    required this.side,
    required this.changes,
    required this.today,
    required this.loadingVessel,
    this.onUpdate,
  });

  final VesselPlanningWebModel job;
  final ClearanceSide side;
  final List<EtaCheck> changes;
  final DateTime today;

  /// The loading vessel's name with its type ("MSC ANNA (CONTAINER)").
  final String loadingVessel;

  /// Null for a user who may not edit: no Update button.
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final amber = mc.toneFg(StatusTone.warning);
    final hasOff = job.offvesselname.trim().isNotEmpty;
    final hasLoad = job.loadingvesselname.trim().isNotEmpty || job.vessel.trim().isNotEmpty;
    final notes = [for (final check in changes) changeText(check, today)].whereType<ChangeText>().toList();
    final officers = [...job.loadingOfficerNames, ...job.offOfficerNames]
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .join(', ');
    final pkg = job.pkg.trim() == '/' ? '' : job.pkg.trim();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(job.jobNo.isEmpty ? '#${job.saleOrderMasterRefId}' : job.jobNo,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontFeatures: _tabular)),
                const SizedBox(height: 2),
                Text([job.customerName.trim(), job.jobName.trim()].where((v) => v.isNotEmpty).join(' · '),
                    style: text.bodyMedium?.copyWith(color: mc.muted)),
              ]),
            ),
            if (side != ClearanceSide.none)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: mc.toneBg(sideTone(side)), borderRadius: BorderRadius.circular(6)),
                  child: Text(sideLabel(side),
                      style: text.labelMedium?.copyWith(color: mc.toneFg(sideTone(side)), fontWeight: FontWeight.w700)),
                ),
              ),
            IconButton(
                onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded), tooltip: 'Close'),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final note in notes)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: mc.toneBg(StatusTone.warning), borderRadius: BorderRadius.circular(12)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber_rounded, size: 18, color: amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(note.sentence,
                          style: text.bodyMedium?.copyWith(color: amber, fontWeight: FontWeight.w600, fontFeatures: _tabular)),
                    ),
                  ]),
                ),
              if (hasOff)
                _Leg(
                  title: hasLoad ? 'Offload from' : 'Off vessel',
                  vessel: job.offvesselname.trim(),
                  copy: job.offvesselname.trim(),
                  status: job.oVesselStatus.trim(),
                  port: job.oPort.trim(),
                  times: offTimes(job),
                  filled: side != ClearanceSide.loading,
                  line: hasLoad,
                  today: today,
                ),
              if (hasLoad)
                _Leg(
                  title: hasOff ? 'Then onboard' : 'Loading vessel',
                  vessel: loadingVessel,
                  copy: job.loadingvesselname.trim(),
                  status: job.lVesselStatus.trim(),
                  port: job.sPort.trim(),
                  times: loadingTimes(job),
                  filled: side != ClearanceSide.off,
                  line: false,
                  today: today,
                ),
              const SizedBox(height: 4),
              Divider(color: mc.outline, height: 20),
              _Fact('Status', job.jobStatus.trim()),
              _Fact('Person in charge', job.picName.trim()),
              _Fact('Package', pkg),
              _Fact('Boarding officers', officers),
              _Fact('PTW', job.ptw.trim()),
              _Fact('Remarks', job.remarks.trim()),
            ]),
          ),
        ),
        if (onUpdate != null)
          DecoratedBox(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: mc.outline))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onUpdate,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Update job'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// One vessel of the job as a dot on a short line: a filled dot is the vessel this row was opened from.
class _Leg extends StatelessWidget {
  const _Leg({
    required this.title,
    required this.vessel,
    required this.copy,
    required this.status,
    required this.port,
    required this.times,
    required this.filled,
    required this.line,
    required this.today,
  });

  final String title;
  final String vessel;

  /// The vessel's name alone, copied when the line is tapped.
  final String copy;

  /// The job's Vessel Status for this vessel; empty for none.
  final String status;
  final String port;
  final LegTimes times;
  final bool filled;
  final bool line;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final text = Theme.of(context).textTheme;
    final parts = [
      if (port.isNotEmpty) port,
      if (times.eta != null) 'ETA ${dayClockText(times.eta!)}',
      if (times.etb != null) 'ETB ${dayClockText(times.etb!)}',
      if (times.etd != null) 'ETD ${dayClockText(times.etd!)}',
    ];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 20,
          child: Column(children: [
            const SizedBox(height: 5),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled ? cs.primary : cs.surface,
                  border: Border.all(color: cs.primary, width: 1.5)),
            ),
            if (line) Expanded(child: Container(width: 1.5, color: cs.primary.withValues(alpha: 0.4), margin: const EdgeInsets.symmetric(vertical: 3))),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: line ? 14 : 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CopyName(
                  copy: copy,
                  label: '$title · ${vessel.isEmpty ? '-' : vessel}',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(status,
                      style: text.labelMedium
                          ?.copyWith(color: mc.toneFg(vesselStatusTone), fontWeight: FontWeight.w700)),
                ),
              if (parts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(parts.join(' · '), style: text.bodySmall?.copyWith(color: mc.muted, fontFeatures: _tabular)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A label and its value on one line; nothing when the value is empty.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 128, child: Text(label, style: text.bodyMedium?.copyWith(color: context.mc.muted))),
        Expanded(child: Text(value, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}
