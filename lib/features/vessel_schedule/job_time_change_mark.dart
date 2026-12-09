import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/ui/premium.dart';

import 'vessel_schedule_api.dart';
import 'vessel_schedule_models.dart';

/// The changed vessel times not seen yet, read once for every job card that shows the mark and read again after
/// two minutes. A failed read shows no marks and never disturbs the list it is on.
class VesselTimeChangeStore {
  VesselTimeChangeStore._();
  static final VesselTimeChangeStore instance = VesselTimeChangeStore._();

  final ValueNotifier<List<VesselTimeChange>> changes = ValueNotifier(const []);
  DateTime? _readAt;
  Future<void>? _reading;

  Future<void> refresh({bool force = false, VesselScheduleApi? api}) {
    final fresh = _readAt != null && DateTime.now().difference(_readAt!) < const Duration(minutes: 2);
    if (!force && fresh) return Future.value();
    return _reading ??= _read(api ?? sl<VesselScheduleApi>()).whenComplete(() => _reading = null);
  }

  Future<void> _read(VesselScheduleApi api) async {
    try {
      changes.value = (await api.openTimeChanges()).map(VesselTimeChange.fromJson).where((c) => c.id > 0).toList();
      _readAt = DateTime.now();
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Vessel time changes for the job mark');
    }
  }
}

/// The red "ETA changed" mark on a job whose vessel time was changed from Vessel Schedule and is not seen yet
/// (change `vessel-schedule-tab`). Nothing when the job has no such change. Tap: the detail, and Seen for the
/// job's person in charge.
class JobTimeChangeMark extends StatefulWidget {
  const JobTimeChangeMark({super.key, required this.saleOrderId, this.api});

  final int saleOrderId;

  /// For tests; the app uses the registered [VesselScheduleApi].
  final VesselScheduleApi? api;

  @override
  State<JobTimeChangeMark> createState() => _JobTimeChangeMarkState();
}

class _JobTimeChangeMarkState extends State<JobTimeChangeMark> {
  @override
  void initState() {
    super.initState();
    VesselTimeChangeStore.instance.refresh(api: widget.api);
  }

  Future<void> _open(List<VesselTimeChange> mine) async {
    final first = mine.first;
    final ids = [for (final c in mine) if (c.canMarkSeen) c.id];
    final seen = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(first.vesselName),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final c in mine)
            for (final line in c.lines) Text(line, style: Px.t(14, weight: FontWeight.w700)),
          if (first.reason.isNotEmpty) Text('Reason: ${first.reason}', style: Px.body),
          const SizedBox(height: 6),
          Text('Changed by ${first.changedByName.isEmpty ? 'someone' : first.changedByName} on Vessel Schedule, ${vesselTime(first.changedAt)}',
              style: Px.small),
          if (ids.isEmpty)
            Text('Waiting for ${first.picName.isEmpty ? 'the person in charge' : first.picName} to press Seen.', style: Px.small),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Close')),
          if (ids.isNotEmpty) FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Seen')),
        ],
      ),
    );
    if (seen != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await (widget.api ?? sl<VesselScheduleApi>()).markSeen(ids);
      await VesselTimeChangeStore.instance.refresh(force: true, api: widget.api);
      messenger.showSnackBar(const SnackBar(content: Text('Marked as seen')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not mark it as seen: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<VesselTimeChange>>(
        valueListenable: VesselTimeChangeStore.instance.changes,
        builder: (context, all, _) {
          final mine = [for (final c in all) if (c.saleOrderId == widget.saleOrderId) c];
          if (mine.isEmpty) return const SizedBox.shrink();
          final label = [
            if (mine.any((c) => c.newEta != null)) 'ETA',
            if (mine.any((c) => c.newEtb != null)) 'ETB',
            if (mine.any((c) => c.newEtd != null)) 'ETD',
          ].join(', ');
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _open(mine),
              child: PChip('Vessel ${label.isEmpty ? 'time' : label} changed', tone: Tone.red, icon: Icons.directions_boat_filled_rounded),
            ),
          );
        },
      );
}
