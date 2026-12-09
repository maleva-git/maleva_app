import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../core/rti/rti_api.dart';
import 'release_no_sheet.dart';

/// fw2 (owner 2026-11-02): the agent's K1 / K2 clearance stops of FW jobs typed by hand. They have no RTI, so no RTI stop
/// card — the release no is given here, with the same sheet as on the stop card. Shows nothing when there are none, or
/// when FW Job Order is off / not reachable (the RTI stops below are not affected).
class FwClearanceStrip extends StatefulWidget {
  const FwClearanceStrip({super.key, required this.from, required this.to, this.api});

  final DateTime from;
  final DateTime to;
  final RtiApi? api;

  @override
  State<FwClearanceStrip> createState() => _FwClearanceStripState();
}

class _FwClearanceStripState extends State<FwClearanceStrip> {
  late final RtiApi _api = widget.api ?? GetIt.instance<RtiApi>();
  List<FwClearanceStop> _stops = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stops = await _api.fwClearanceStops(widget.from, widget.to);
      if (mounted) setState(() => _stops = stops);
    } catch (_) {
      // quiet: this strip is an extra; the RTI stops keep working without it
      if (mounted) setState(() => _stops = const []);
    }
  }

  Future<void> _open(FwClearanceStop stop) async {
    await showReleaseNoSheet(context, stopId: stop.stopId, title: stop.fwJobNo ?? 'FW job', fwJob: true);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_stops.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FFF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF4AFF79)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Clearance FW jobs (no RTI)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 6),
          for (final s in _stops) _row(s),
        ],
      ),
    );
  }

  Widget _row(FwClearanceStop s) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(s.allReleased ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18, color: s.allReleased ? Colors.green : Colors.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s.fwJobNo ?? s.fwJobId} · ${s.activityType ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text('${s.place ?? ''} · ${releaseDayText(s.day)} · released ${s.released} of ${s.jobs}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _open(s),
            icon: const Icon(Icons.confirmation_number_outlined, size: 18),
            label: const Text('Release no'),
          ),
        ],
      ),
    );
  }
}

/// "2026-11-02" → "02/11"; empty stays empty.
String releaseDayText(String? isoDay) {
  if (isoDay == null || isoDay.length < 10) return '';
  return '${isoDay.substring(8, 10)}/${isoDay.substring(5, 7)}';
}
