import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/sale_order/job_handling_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/transaction/salesorder/add/view/salesorderadd_tab.dart';

import 'job_handling_models.dart';
import 'job_handling_sheets.dart';

/// The web's `/dashboard/customerservice/workload`, the same path in the app's router.
const String csWorkloadPath = '/dashboard/customerservice/workload';

/// CS Workload (change js4, the same Java API as the web page): open jobs per Handled by person, how many are stuck,
/// waiting for their date or have no date; tap a person for their jobs, tap a job to open it. Read only.
class CsWorkloadPage extends StatefulWidget {
  const CsWorkloadPage({super.key, this.api});

  /// For tests; the app uses the registered [JobHandlingApi].
  final JobHandlingApi? api;

  @override
  State<CsWorkloadPage> createState() => _CsWorkloadPageState();
}

class _CsWorkloadPageState extends State<CsWorkloadPage> {
  late final JobHandlingApi _api = widget.api ?? sl<JobHandlingApi>();
  Workload? _data;
  String? _error;
  bool _loading = true;

  /// false = everyone; true = only [_person] (null = jobs with no owner).
  bool _onePerson = false;
  int? _person;
  String _personName = '';
  WorkloadView _view = WorkloadView.stuck;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.workload();
      if (mounted) setState(() => _data = data);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS workload load');
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: CustomGradientAppBar(
          title: 'CS Workload',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: MalevaThemeScope(child: RefreshIndicator(onRefresh: _load, child: _body(context))),
      );

  Widget _body(BuildContext context) {
    final mc = context.mc;
    if (_loading && _data == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _data == null) {
      return ListView(children: [
        Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)),
      ]);
    }
    final data = _data ?? const Workload(ready: false);
    if (!data.ready) {
      return ListView(children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Not set up yet: the owner runs db/handledby/hb-01-job-handled-by.sql first.',
              textAlign: TextAlign.center, style: TextStyle(color: mc.toneFg(StatusTone.warning))),
        ),
      ]);
    }
    final jobs = workloadJobsFor(data.jobs, everyone: !_onePerson, person: _person, view: _view);
    final stuck = data.people.fold<int>(0, (n, p) => n + p.stuck);
    final open = data.people.fold<int>(0, (n, p) => n + p.open);
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
      Text('$open open jobs · $stuck stuck${data.asOf != null ? ' · ${jobHistoryValue(data.asOf)}' : ''}',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mc.muted)),
      const SizedBox(height: 8),
      _personRow(context, null, 'Everyone', open, stuck, null, selected: !_onePerson),
      for (final p in data.people)
        _personRow(context, p, p.handledById == null ? 'No owner' : p.name, p.open, p.stuck, p,
            selected: _onePerson && _person == p.handledById),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        for (final v in WorkloadView.values)
          ChoiceChip(
            label: Text(workloadViewLabels[v]!),
            selected: _view == v,
            onSelected: (_) => setState(() => _view = v),
          ),
      ]),
      const SizedBox(height: 8),
      Text(
        '${_onePerson ? (_personName.isEmpty ? 'No owner' : _personName) : 'Everyone'} · '
        '${workloadViewLabels[_view]} · ${jobs.length} job${jobs.length == 1 ? '' : 's'}',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mc.muted),
      ),
      const SizedBox(height: 6),
      if (jobs.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No jobs here.', textAlign: TextAlign.center, style: TextStyle(color: mc.muted)),
        ),
      for (final j in jobs) _jobCard(context, j),
      const SizedBox(height: 12),
      Text(_rulesText(data), style: TextStyle(fontSize: 11, color: mc.muted)),
    ]);
  }

  String _rulesText(Workload data) {
    final limits = data.officeLimits.entries.map((e) => '${e.key} ${e.value} day${e.value == 1 ? '' : 's'}').join(', ');
    return 'Stuck: a job date passed more than ${data.dateGraceDays} days and the status has not moved'
        '${limits.isEmpty ? '' : '; or longer than: $limits'}.';
  }

  Widget _personRow(BuildContext context, WorkloadPerson? p, String name, int open, int stuck, WorkloadPerson? row,
      {required bool selected}) {
    final mc = context.mc;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      color: selected ? mc.toneBg(StatusTone.info) : null,
      child: ListTile(
        dense: true,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: row == null
            ? null
            : Text('Waiting ${row.waiting} · No date ${row.noDate} · Oldest ${row.oldestDays} days',
                style: TextStyle(fontSize: 11, color: mc.muted)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          _count(context, '$open', 'open', StatusTone.neutral),
          const SizedBox(width: 6),
          _count(context, '$stuck', 'stuck', stuck > 0 ? StatusTone.danger : StatusTone.neutral),
        ]),
        onTap: () => setState(() {
          if (p == null) {
            _onePerson = false;
            _person = null;
            _personName = '';
          } else {
            _onePerson = true;
            _person = p.handledById;
            _personName = p.handledById == null ? '' : p.name;
          }
        }),
      ),
    );
  }

  Widget _count(BuildContext context, String n, String label, StatusTone tone) {
    final mc = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(10)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(n, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: mc.toneFg(tone))),
        Text(label, style: TextStyle(fontSize: 9, color: mc.toneFg(tone))),
      ]),
    );
  }

  Widget _jobCard(BuildContext context, WorkloadJob j) {
    final mc = context.mc;
    final tone = switch (j.state) {
      WorkloadState.stuck => StatusTone.danger,
      WorkloadState.waiting => StatusTone.info,
      WorkloadState.ok => StatusTone.success,
      WorkloadState.noDate => StatusTone.warning,
      WorkloadState.noRule => StatusTone.neutral,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SalesOrdersAdd(saleOrderId: j.id))),
        onLongPress: () => showJobHistorySheet(context, saleOrderId: j.id, jobNo: j.jobNo, api: _api),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(j.jobNo ?? '${j.id}',
                      style: TextStyle(fontWeight: FontWeight.w900, color: mc.toneFg(StatusTone.primary)))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(999)),
                child: Text(workloadStateLabels[j.state]!,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: mc.toneFg(tone))),
              ),
            ]),
            const SizedBox(height: 2),
            Text(j.customer ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text('${j.status} · ${j.handledByName ?? 'No owner'}', style: TextStyle(fontSize: 12, color: mc.muted)),
            if (j.reason.isNotEmpty) Text(j.reason, style: TextStyle(fontSize: 12, color: mc.toneFg(tone))),
          ]),
        ),
      ),
    );
  }
}
