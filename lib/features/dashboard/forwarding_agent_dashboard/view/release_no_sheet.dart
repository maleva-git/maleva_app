import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../core/network/api_failure.dart';
import '../../../../core/rti/rti_api.dart';
import '../../../../core/theme/tokens.dart';
import 'release_proof_sheet.dart';

/// C3 (forwarding clean-up, owner 2026-10-26): the agent gives the release no on the stop card he already uses —
/// one release no per job on the truck. Saved on the job's forwarding leg (the same place the old FW Update wrote).
/// [fwJob] (fw2, 2026-11-02): the stop is a clearance stop of an FW job typed by hand, not an RTI stop.
Future<void> showReleaseNoSheet(BuildContext context, {required int stopId, required String title, bool fwJob = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ReleaseNoSheet(stopId: stopId, title: title, fwJob: fwJob),
    ),
  );
}

class ReleaseNoSheet extends StatefulWidget {
  const ReleaseNoSheet({super.key, required this.stopId, required this.title, this.api, this.fwJob = false});

  final int stopId;
  final String title;
  final RtiApi? api;
  final bool fwJob;

  @override
  State<ReleaseNoSheet> createState() => _ReleaseNoSheetState();
}

class _ReleaseNoSheetState extends State<ReleaseNoSheet> {
  late final RtiApi _api = widget.api ?? GetIt.instance<RtiApi>();
  List<StopJob>? _jobs;
  String? _error;
  String? _saving;
  final Map<String, TextEditingController> _boxes = {};

  /// One box per job leg: a job with two or three K8 has a release no per K8 leg (owner 2026-11-02).
  static String _key(StopJob job) => '${job.jobId}-${job.leg}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final jobs = widget.fwJob ? await _api.fwStopJobs(widget.stopId) : await _api.stopJobs(widget.stopId);
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiFailure ? e.message : 'Could not load the jobs');
    }
  }

  TextEditingController _box(StopJob job) =>
      _boxes.putIfAbsent(_key(job), () => TextEditingController(text: job.releaseNo ?? ''));

  Future<void> _save(StopJob job) async {
    final text = _box(job).text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type the release no')));
      return;
    }
    setState(() => _saving = _key(job));
    try {
      final jobs = widget.fwJob
          ? await _api.saveFwStopRelease(widget.stopId, job.jobId, text, leg: job.leg)
          : await _api.saveStopRelease(widget.stopId, job.jobId, text, leg: job.leg);
      if (!mounted) return;
      setState(() => _jobs = jobs);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Release no saved for ${releaseRowLabel(job, jobs, withForm: false)}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e is ApiFailure ? e.message : 'Could not save the release no')));
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  /// Opens the job leg's release proof; reloads the rows after so the file count is right.
  Future<void> _proof(StopJob job, List<StopJob> all) async {
    await showReleaseProofSheet(context,
        stopId: widget.stopId, job: job, label: releaseRowLabel(job, all), fwJob: widget.fwJob, api: _api);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _jobs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Release no · ${widget.title}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('One release no for each job and K form on this truck.', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 12),
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          if (jobs == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
          if (jobs != null && jobs.isEmpty) Text(widget.fwJob ? 'No jobs on this FW job.' : 'No jobs on this RTI.'),
          if (jobs != null && jobs.isNotEmpty)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: jobs.length,
                separatorBuilder: (_, __) => const Divider(height: 16),
                itemBuilder: (_, i) {
                  final job = jobs[i];
                  final saved = (job.releaseNo ?? '').isNotEmpty;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(saved ? Icons.check_circle : Icons.radio_button_unchecked,
                              size: 18, color: saved ? Colors.green : Colors.grey),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(releaseRowLabel(job, jobs),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      if ((job.customer ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 24),
                          child: Text(job.customer!, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        ),
                      const SizedBox(height: 6),
                      // fw6 (owner 2026-11-11): the release no belongs to the SMK no — no box until the office types it
                      if (job.smkFirst)
                        const Padding(
                          padding: EdgeInsets.only(left: 24),
                          child: Text(smkFirstText, style: TextStyle(fontSize: 13, color: Colors.deepOrange, fontWeight: FontWeight.w600)),
                        )
                      else
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _box(job),
                              decoration: const InputDecoration(
                                labelText: 'Release no',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _save(job),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _saving == null ? () => _save(job) : null,
                            child: _saving == _key(job)
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text('Save'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // owner 2026-11-03: a photo / PDF for every release no (camera, photos or file), kept per SMK no
                      if (!job.smkFirst)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _proof(job, jobs),
                          style: TextButton.styleFrom(
                            foregroundColor: job.proofFiles > 0 ? AppTokens.statusSuccess : AppTokens.brandPrimary,
                            backgroundColor: (job.proofFiles > 0 ? AppTokens.statusSuccess : AppTokens.brandPrimary).withValues(alpha: 0.08),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: Icon(job.proofFiles > 0 ? Icons.attach_file : Icons.add_a_photo_outlined, size: 18),
                          label: Text(job.proofFiles > 0 ? 'Proof · ${job.proofFiles} file${job.proofFiles == 1 ? '' : 's'}' : 'Add photo / PDF',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
