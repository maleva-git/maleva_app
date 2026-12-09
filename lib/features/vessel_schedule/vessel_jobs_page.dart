import 'package:flutter/material.dart';
import 'package:maleva/core/ui/premium.dart';

import 'vessel_schedule_models.dart';

/// What the user decided: the job legs that get the new times, and the reason ('' when none).
class VesselJobsPick {
  const VesselJobsPick(this.legs, this.reason);
  final List<VesselJobLeg> legs;
  final String reason;
}

/// "Which jobs get the new times?" (change `vessel-schedule-tab`), the web's window on the phone: every open job of
/// the vessel, the same voyage ticked, the other voyages shown and not ticked. Back = nothing is saved.
class VesselJobsPage extends StatefulWidget {
  const VesselJobsPage({super.key, required this.vesselName, required this.scn, required this.lines, required this.legs});

  final String vesselName;
  final String scn;

  /// "ETA 15 Nov 08:00 → 17 Nov 06:30", per changed time.
  final List<String> lines;
  final List<VesselJobLeg> legs;

  @override
  State<VesselJobsPage> createState() => _VesselJobsPageState();
}

class _VesselJobsPageState extends State<VesselJobsPage> {
  late final Set<String> _ticked = {for (final leg in widget.legs) if (leg.sameVoyage) leg.key};
  String _reason = '';

  List<VesselJobLeg> get _picked => [for (final leg in widget.legs) if (_ticked.contains(leg.key)) leg];
  int get _jobs => {for (final leg in _picked) leg.saleOrderId}.length;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Px.page,
        appBar: AppBar(title: const Text('Which jobs get the new times?')),
        body: Column(children: [
          Container(
            width: double.infinity,
            color: Px.card,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${widget.vesselName}${widget.scn.isEmpty ? '' : '  ·  SCN ${widget.scn}'}', style: Px.t(15, weight: FontWeight.w800)),
              for (final line in widget.lines) Text(line, style: Px.t(14, weight: FontWeight.w700, color: Px.blue)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _reason,
                isDense: true,
                decoration: const InputDecoration(labelText: 'Reason (optional)', isDense: true, border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: '', child: Text('No reason')),
                  for (final reason in changeReasons) DropdownMenuItem(value: reason, child: Text(reason)),
                ],
                onChanged: (value) => setState(() => _reason = value ?? ''),
              ),
              const SizedBox(height: 8),
              Text('Ticked jobs are changed. A ticked job with no SCN also gets this SCN.', style: Px.small),
              Row(children: [
                TextButton(onPressed: () => setState(() => _ticked.addAll(widget.legs.map((l) => l.key))), child: const Text('Tick all')),
                TextButton(onPressed: () => setState(_ticked.clear), child: const Text('Untick all')),
              ]),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              itemCount: widget.legs.length,
              itemBuilder: (_, i) {
                final leg = widget.legs[i];
                final on = _ticked.contains(leg.key);
                return PCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: EdgeInsets.zero,
                  color: on ? Px.blueSoft : Px.card,
                  child: CheckboxListTile(
                    value: on,
                    onChanged: (value) => setState(() => value == true ? _ticked.add(leg.key) : _ticked.remove(leg.key)),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Row(children: [
                      Expanded(child: Text(leg.jobNo, style: Px.t(14, weight: FontWeight.w800))),
                      PChip(leg.sameVoyage ? 'Same voyage' : 'Other voyage', tone: leg.sameVoyage ? Tone.green : Tone.amber),
                    ]),
                    subtitle: Text(
                        [
                          leg.legName,
                          'ETA ${vesselTime(leg.eta)}',
                          if (leg.scn.isNotEmpty) 'SCN ${leg.scn}' else 'no SCN',
                          if (leg.saleDate != null) 'Sale ${vesselDay(leg.saleDate!)}',
                          if (leg.status.isNotEmpty) leg.status,
                          if (leg.picName.isNotEmpty) leg.picName,
                        ].join(' · '),
                        style: Px.small),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, VesselJobsPick(_picked, _reason)),
                  child: Text(_jobs == 0 ? 'Save, change no job' : 'Save and change $_jobs ${_jobs == 1 ? 'job' : 'jobs'}'),
                ),
              ),
            ),
          ),
        ]),
      );
}
