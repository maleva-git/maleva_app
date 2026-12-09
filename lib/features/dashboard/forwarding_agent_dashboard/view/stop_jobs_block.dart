import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../core/rti/rti_api.dart';
import 'release_no_sheet.dart';
import 'stop_colors.dart';

/// The jobs on the truck, shown on the agent's stop card (owner 2026-11-02), so he sees them without opening a sheet.
/// With [withRelease] (every forwarding stop) each row says whether its release no is given and the Release no button
/// opens the sheet to type them. A job with two or three K8 shows one row per K8 leg. Reloads after the sheet closes.
class StopJobsBlock extends StatefulWidget {
  const StopJobsBlock({super.key, required this.stopId, required this.title, required this.withRelease, this.api});

  final int stopId;
  final String title;
  final bool withRelease;
  final RtiApi? api;

  @override
  State<StopJobsBlock> createState() => _StopJobsBlockState();
}

class _StopJobsBlockState extends State<StopJobsBlock> {
  String get _title => widget.withRelease ? 'JOBS AT THIS STOP' : 'JOBS ON THIS TRUCK';

  late final RtiApi _api = widget.api ?? GetIt.instance<RtiApi>();
  List<StopJob>? _jobs;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final jobs = await _api.stopJobs(widget.stopId);
      if (mounted) setState(() { _jobs = jobs; _failed = false; });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _openSheet() async {
    await showReleaseNoSheet(context, stopId: widget.stopId, title: widget.title);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _jobs;
    final missing = jobs == null ? 0 : missingRelease(jobs).length;
    final fw = jobs == null
        ? ''
        : jobs.map((j) => (j.fwJobNo ?? '').trim()).firstWhere((n) => n.isNotEmpty, orElse: () => '');
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                // fw3: a break seal / K stop lists only the K forms released here (Westport and Southport see their own)
                child: Text(jobs == null ? _title : '$_title · ${jobs.map((j) => j.jobId).toSet().length}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: StopColors.textMuted, letterSpacing: 0.8)),
              ),
              if (fw.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: StopColors.chip, borderRadius: BorderRadius.circular(6)),
                  child: Text(fw, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: StopColors.brand)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (_failed)
            TextButton(onPressed: _load, child: const Text('Could not load the jobs. Tap to try again.'))
          else if (jobs == null)
            const Padding(padding: EdgeInsets.all(6), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (jobs.isEmpty)
            const Text('No jobs on this RTI.', style: TextStyle(fontSize: 12, color: StopColors.textMuted))
          else
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: StopColors.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < jobs.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: StopColors.border),
                    _row(jobs[i], jobs),
                  ],
                ],
              ),
            ),
          if (widget.withRelease && jobs != null && jobs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(missing == 0 ? Icons.verified_rounded : Icons.pending_actions_rounded,
                      size: 16, color: missing == 0 ? StopColors.done : StopColors.pending),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(missing == 0 ? 'All release nos given' : '$missing without release no',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: missing == 0 ? StopColors.done : StopColors.pending)),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _openSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: StopColors.brandLight,
                      foregroundColor: StopColors.brand,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.confirmation_number_outlined, size: 18),
                    label: const Text('Release no'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// One job: the SMK no big (job no until it is typed), the customer under it, the K form on the right, and the
  /// release no when this agent gives it.
  Widget _row(StopJob j, List<StopJob> all) {
    final given = (j.releaseNo ?? '').trim().isNotEmpty;
    final smk = (j.smkNo ?? '').trim();
    final several = all.where((o) => o.jobId == j.jobId).length > 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.withRelease)
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 8),
              child: Icon(given ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                  size: 17, color: given ? StopColors.done : StopColors.pending),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(TextSpan(children: [
                  if (smk.isNotEmpty) const TextSpan(text: 'SMK ', style: TextStyle(color: StopColors.textDim, fontSize: 11.5)),
                  TextSpan(
                      text: smk.isNotEmpty ? smk : (j.jobNo ?? '${j.jobId}'),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 0.3, color: StopColors.text)),
                  if (smk.isEmpty)
                    const TextSpan(text: '  no SMK no yet', style: TextStyle(fontSize: 11.5, color: StopColors.pending)),
                ])),
                if ((j.customer ?? '').trim().isNotEmpty)
                  Text(j.customer!.trim(), style: const TextStyle(fontSize: 12, color: StopColors.textMuted)),
                if (widget.withRelease)
                  Text(given ? 'Release no ${j.releaseNo!.trim()}' : 'No release no yet',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, color: given ? StopColors.done : StopColors.pending)),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: StopColors.chip, borderRadius: BorderRadius.circular(6)),
            child: Text('${j.formType ?? 'K8'}${several ? ' · leg ${j.leg}' : ''}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: StopColors.brand)),
          ),
        ],
      ),
    );
  }
}

