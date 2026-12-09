import 'package:flutter/material.dart';
import 'package:maleva/core/ui/premium.dart';

import 'vessel_jobs_page.dart';
import 'vessel_schedule_api.dart';
import 'vessel_schedule_models.dart';

/// Opens the sheet that changes one vessel's SCN and times. Answers true when the row was saved.
Future<bool?> showVesselEditSheet(BuildContext context, {required VesselScheduleApi api, required VesselRow row}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Px.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => VesselEditSheet(api: api, row: row),
    );

/// Change a vessel's times on the phone (change `vessel-schedule-tab`): tap a time, or one quick shift button that
/// moves ETA, ETB and ETD together, or take the port's own time. Save asks which jobs follow, as the web does.
class VesselEditSheet extends StatefulWidget {
  const VesselEditSheet({super.key, required this.api, required this.row});

  final VesselScheduleApi api;
  final VesselRow row;

  @override
  State<VesselEditSheet> createState() => _VesselEditSheetState();
}

class _VesselEditSheetState extends State<VesselEditSheet> {
  late DateTime? _eta = widget.row.eta;
  late DateTime? _etb = widget.row.etb;
  late DateTime? _etd = widget.row.etd;

  /// A vessel mostly berths when it arrives (owner 2026-11-13): a new ETA is also given to ETB while ETB is empty or
  /// still the same as the old ETA. An ETB set to another time is left alone, and ETB can always be changed after.
  void _setEta(DateTime? value) {
    if (_etb == null || sameMinute(_etb, _eta)) _etb = value;
    _eta = value;
  }
  late final _scn = TextEditingController(text: widget.row.scn);
  bool _saving = false;
  String? _error;

  VesselRow get _row => widget.row;

  bool get _timeChanged =>
      (_eta != null && !sameMinute(_eta, _row.eta)) ||
      (_etb != null && !sameMinute(_etb, _row.etb)) ||
      (_etd != null && !sameMinute(_etd, _row.etd));

  bool get _changed =>
      !sameMinute(_eta, _row.eta) || !sameMinute(_etb, _row.etb) || !sameMinute(_etd, _row.etd) || _scn.text.trim() != _row.scn.trim();

  @override
  void dispose() {
    _scn.dispose();
    super.dispose();
  }

  Future<void> _pick(DateTime? current, void Function(DateTime value) set) async {
    final start = current ?? _eta ?? DateTime.now();
    final day = await showDatePicker(
        context: context, initialDate: start, firstDate: DateTime(start.year - 2), lastDate: DateTime(start.year + 3));
    if (day == null || !mounted) return;
    // always the 24-hour clock, whatever the phone is set to (owner 2026-11-12): 14:30, never 2:30 PM
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (time == null || !mounted) return;
    setState(() => set(DateTime(day.year, day.month, day.day, time.hour, time.minute)));
  }

  void _shift(int hours) => setState(() {
        final by = Duration(hours: hours);
        _eta = _eta?.add(by);
        _etb = _etb?.add(by);
        _etd = _etd?.add(by);
      });

  void _usePortTime() => setState(() {
        _setEta(_row.portEta ?? _eta);
        _etd = _row.portEtd ?? _etd;
      });

  Future<void> _save() async {
    // The SCN may stay empty and be filled in later (owner 2026-11-12).
    final scn = _scn.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final save = _row.toSave(scn: scn, eta: _eta, etb: _etb, etd: _etd);
      var jobs = 0;
      if (_timeChanged) {
        // A changed time: read the vessel's open jobs now and let the user tick the ones that follow.
        final legs = (await widget.api.jobLegs(_row.id)).map(VesselJobLeg.fromJson).where((l) => l.saleOrderId > 0).toList();
        if (legs.isNotEmpty) {
          if (!mounted) return;
          final picked = await Navigator.push<VesselJobsPick>(
            context,
            MaterialPageRoute(
              builder: (_) => VesselJobsPage(
                vesselName: _row.vesselName,
                scn: _row.scn,
                lines: changeLines(_row.eta, sameMinute(_eta, _row.eta) ? null : _eta, _row.etb,
                    sameMinute(_etb, _row.etb) ? null : _etb, _row.etd, sameMinute(_etd, _row.etd) ? null : _etd),
                legs: legs,
              ),
            ),
          );
          if (picked == null) {
            if (mounted) setState(() => _saving = false);
            return;
          }
          if (picked.legs.isNotEmpty) save['jobLegs'] = [for (final leg in picked.legs) leg.toRef()];
          if (picked.reason.isNotEmpty) save['reason'] = picked.reason;
          jobs = {for (final leg in picked.legs) leg.saleOrderId}.length;
        }
      }
      await widget.api.save([save]);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(jobs > 0 ? 'Saved, $jobs ${jobs == 1 ? 'job' : 'jobs'} changed' : 'Saved')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$e';
        });
      }
    }
  }

  void _history() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Px.card,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => VesselHistorySheet(api: widget.api, row: _row),
      );

  @override
  Widget build(BuildContext context) {
    final order = timeOrderIssue(_eta, _etb, _etd);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Px.line, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(_row.vesselName, style: Px.title)),
            TextButton.icon(onPressed: _history, icon: const Icon(Icons.history_rounded, size: 18), label: const Text('History')),
          ]),
          if (_row.port.isNotEmpty) Text(_row.port, style: Px.small),
          const SizedBox(height: 12),
          TextField(
            controller: _scn,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'SCN Number (optional)', isDense: true, border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          _timeTile('ETA', 'Arrival', _eta, _setEta),
          _timeTile('ETB', 'Berthing', _etb, (v) => _etb = v),
          _timeTile('ETD', 'Departure', _etd, (v) => _etd = v),
          if (_eta != null) ...[
            const SizedBox(height: 4),
            Text('Move ETA, ETB and ETD together', style: Px.caps),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final (hours, label) in quickShifts)
                ActionChip(label: Text(label), onPressed: _saving ? null : () => _shift(hours), backgroundColor: Px.soft, side: const BorderSide(color: Px.line)),
            ]),
          ],
          if (_row.portEta != null || _row.portEtd != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Px.amberSoft, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.anchor_rounded, size: 18, color: Px.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      '${_row.portName} says ${[if (_row.portEta != null) 'ETA ${vesselTime(_row.portEta)}', if (_row.portEtd != null) 'ETD ${vesselTime(_row.portEtd)}'].join(', ')}',
                      style: Px.t(13, weight: FontWeight.w600, color: Px.amber)),
                ),
                TextButton(onPressed: _saving ? null : _usePortTime, child: const Text('Use port time')),
              ]),
            ),
          ],
          if (_row.etaDiffers.any((job) => !sameMinute(job.eta, _eta))) ...[
            const SizedBox(height: 12),
            // A job's ETA was changed on the job (Vessel Planning, job screen) and the vessel's row was not.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Px.redSoft, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ETA changed on the job, not on the vessel', style: Px.t(13, weight: FontWeight.w800, color: Px.red)),
                Text('Check with the port. If the vessel really moved, use the time and save: you then choose all jobs that follow.',
                    style: Px.small),
                for (final job in _row.etaDiffers.where((job) => !sameMinute(job.eta, _eta)))
                  Row(children: [
                    Expanded(
                      child: Text('${job.jobNo} · ${job.legName} ETA ${vesselTime(job.eta)}${job.picName.isEmpty ? '' : ' · ${job.picName}'}',
                          style: Px.t(13, weight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: _saving || job.eta == null ? null : () => setState(() => _setEta(job.eta)),
                      child: const Text('Use'),
                    ),
                  ]),
              ]),
            ),
          ],
          if (order != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.warning_amber_rounded, size: 18, color: Px.amber),
              const SizedBox(width: 6),
              Expanded(child: Text('$order. You can still save.', style: Px.t(13, weight: FontWeight.w600, color: Px.amber))),
            ]),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: Px.t(13, weight: FontWeight.w600, color: Px.red)),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving || !_changed ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded),
              label: Text(_changed ? 'Save' : 'Nothing changed'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _timeTile(String label, String caption, DateTime? value, void Function(DateTime value) set) {
    final was = switch (label) { 'ETA' => _row.eta, 'ETB' => _row.etb, _ => _row.etd };
    final changed = !sameMinute(value, was);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _saving ? null : () => _pick(value, set),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: changed ? Px.amberSoft : Px.soft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: changed ? Px.amber : Px.line),
          ),
          child: Row(children: [
            SizedBox(width: 44, child: Text(label, style: Px.t(13, weight: FontWeight.w800, color: Px.sub))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value == null ? 'Tap to set' : vesselTime(value), style: Px.t(16, weight: FontWeight.w800, color: value == null ? Px.muted : Px.ink)),
                Text(changed && was != null ? 'Was ${vesselTime(was)}' : caption, style: Px.t(11, color: Px.muted)),
              ]),
            ),
            const Icon(Icons.edit_calendar_rounded, size: 20, color: Px.sub),
          ]),
        ),
      ),
    );
  }
}

/// A row's time changes, newest first: old and new time, who, when, why.
class VesselHistorySheet extends StatefulWidget {
  const VesselHistorySheet({super.key, required this.api, required this.row});

  final VesselScheduleApi api;
  final VesselRow row;

  @override
  State<VesselHistorySheet> createState() => _VesselHistorySheetState();
}

class _VesselHistorySheetState extends State<VesselHistorySheet> {
  late final Future<List<VesselHistoryRow>> _rows =
      widget.api.history(widget.row.id).then((list) => list.map(VesselHistoryRow.fromJson).toList());

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Time changes', style: Px.title),
              Text(widget.row.vesselName, style: Px.small),
              const SizedBox(height: 10),
              Flexible(
                child: FutureBuilder<List<VesselHistoryRow>>(
                  future: _rows,
                  builder: (context, snap) {
                    if (snap.hasError) return Text('Could not load the time changes: ${snap.error}', style: Px.t(13, color: Px.red));
                    if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
                    final rows = snap.data!;
                    if (rows.isEmpty) return Text('No time of this vessel has been changed yet.', style: Px.body);
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 16, color: Px.line),
                      itemBuilder: (_, i) {
                        final r = rows[i];
                        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final line in r.lines) Text(line, style: Px.t(14, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                              [
                                '${vesselTime(r.changedAt)} by ${r.changedByName.isEmpty ? 'someone' : r.changedByName}',
                                if (r.reason.isNotEmpty) r.reason,
                                '${r.jobsChanged} ${r.jobsChanged == 1 ? 'job' : 'jobs'} changed',
                              ].join(' · '),
                              style: Px.small),
                        ]);
                      },
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}
