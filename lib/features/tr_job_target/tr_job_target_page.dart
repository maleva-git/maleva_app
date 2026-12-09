import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'tr_job_target_api.dart';
import 'tr_job_target_models.dart';

/// TR Job Target (change `tr-job-target`): TR jobs on the plans against the day, week, month and year targets, from
/// the same Java API as the web page. One week at a time, the week before and after, the last weeks, and the jobs
/// behind a day. Read only: the targets are set on the web.
class TrJobTargetPage extends StatefulWidget {
  const TrJobTargetPage({super.key, this.api, this.today, this.embedded = false});

  /// True inside a dashboard tab (the Transport dashboard): the body only, without its own app bar.
  final bool embedded;

  /// For tests; the app uses the registered [TrJobTargetApi] and the phone's date.
  final TrJobTargetApi? api;
  final DateTime? today;

  @override
  State<TrJobTargetPage> createState() => _TrJobTargetPageState();
}

class _TrJobTargetPageState extends State<TrJobTargetPage> {
  late final TrJobTargetApi _api = widget.api ?? sl<TrJobTargetApi>();
  late DateTime _from = weekStart(widget.today ?? DateTime.now());
  TrSummary? _summary;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final asked = _from;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = TrSummary.fromJava(await _api.summary(asked, addDays(asked, 6)));
      if (mounted && asked == _from) setState(() => _summary = summary);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'TR job target load');
      if (mounted && asked == _from) setState(() => _error = '$e');
    } finally {
      if (mounted && asked == _from) setState(() => _loading = false);
    }
  }

  void _open(DateTime monday) {
    if (monday == _from) return;
    setState(() => _from = monday);
    _load();
  }

  void _showJobs(TrDay day) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Px.card,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
        builder: (_) => _DayJobsSheet(api: _api, day: day),
      );

  @override
  Widget build(BuildContext context) {
    final body = RefreshIndicator(onRefresh: _load, child: _body());
    if (widget.embedded) return ColoredBox(color: Px.page, child: body);
    return Scaffold(
      backgroundColor: Px.page,
      appBar: CustomGradientAppBar(
        title: 'TR Job Target',
        isTablet: MediaQuery.sizeOf(context).width >= 600,
        showBackButton: true,
      ),
      body: body,
    );
  }

  Widget _body() {
    final s = _summary;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        _weekBar(),
        if (_loading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator(minHeight: 2)),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Px.red)),
          ),
        if (s != null) ...[
          const SizedBox(height: 10),
          if (s.todayRow != null) _todayCard(s.todayRow!),
          _PeriodCard(title: 'This week', period: s.week),
          _PeriodCard(title: 'This month', period: s.month),
          _PeriodCard(title: 'This year', period: s.year),
          const SizedBox(height: 4),
          _lastWeeks(s),
          const SizedBox(height: 10),
          _daysCard(s),
          const SizedBox(height: 10),
          Text(
            'Counted from Planning only: a TR job counts once, on its pickup date in the plan (the plan\'s From date '
            'when the pickup is outside From - To). A job not yet on a plan is not counted; it shows on its day as "in sale order, not planned". A job that goes as two truck loads (SHIP 1 and 2 in Planning) counts as two. Cancelled jobs are left '
            'out. Week = Monday to Sunday.${s.targetSaved ? '' : ' No target is saved yet: the standard targets are used.'} '
            'The targets are set on the web.',
            style: const TextStyle(fontSize: 11, color: Px.muted),
          ),
        ],
      ],
    );
  }

  Widget _weekBar() {
    final thisWeek = weekStart(widget.today ?? DateTime.now());
    return Row(children: [
      IconButton(
        key: const Key('tr_week_before'),
        tooltip: 'Week before',
        onPressed: () => _open(addDays(_from, -7)),
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(
        child: Text(rangeLabel(_from, addDays(_from, 6)),
            key: const Key('tr_week_label'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, color: Px.ink)),
      ),
      IconButton(
        key: const Key('tr_week_after'),
        tooltip: 'Week after',
        onPressed: () => _open(addDays(_from, 7)),
        icon: const Icon(Icons.chevron_right_rounded),
      ),
      if (_from != thisWeek)
        TextButton(key: const Key('tr_this_week'), onPressed: () => _open(thisWeek), child: const Text('This week')),
    ]);
  }

  Widget _todayCard(TrDay d) {
    final short = d.target - d.jobs;
    return _Card(
      child: _Progress(
        title: 'Today',
        done: d.jobs,
        target: d.target,
        line: short > 0 ? '$short short' : (short == 0 ? 'On target' : '${-short} over'),
        good: short <= 0,
      ),
    );
  }

  Widget _lastWeeks(TrSummary s) => SizedBox(
        height: 52,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: s.lastWeeks.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final w = s.lastWeeks[i];
            final good = w.jobs >= w.target;
            final selected = w.from == _from;
            return InkWell(
              key: Key('tr_week_${isoDay(w.from)}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => _open(w.from),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: good ? Px.greenSoft : Px.redSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: selected ? Px.blue : Px.line, width: selected ? 1.6 : 1),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(rangeLabel(w.from, w.to), style: const TextStyle(fontSize: 10, color: Px.sub)),
                  Text('${w.jobs} / ${w.target}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: good ? Px.green : Px.red)),
                ]),
              ),
            );
          },
        ),
      );

  Widget _daysCard(TrSummary s) => _Card(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final d in s.days) _DayRow(day: d, month: s.month, onTap: () => _showJobs(d)),
          const Divider(height: 1, color: Px.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              const Expanded(child: Text('Total of these days', style: TextStyle(fontWeight: FontWeight.w700, color: Px.ink))),
              Text('${s.rangeJobs} / ${s.rangeTarget}', style: const TextStyle(fontWeight: FontWeight.w800, color: Px.ink)),
            ]),
          ),
        ]),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(12)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
        child: child,
      );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.title, required this.done, required this.target, required this.line, required this.good, this.sub = ''});

  final String title;
  final int done;
  final int target;
  final String line;
  final String sub;
  final bool good;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Px.sub, letterSpacing: 0.4)),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          TextSpan(text: '$done', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Px.ink)),
          TextSpan(text: ' / $target', style: const TextStyle(fontSize: 13, color: Px.muted)),
        ])),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: share(done, target),
            minHeight: 6,
            backgroundColor: Px.soft,
            valueColor: AlwaysStoppedAnimation(good ? Px.green : Px.blue),
          ),
        ),
        const SizedBox(height: 6),
        Text(line, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: good ? Px.green : Px.red)),
        if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 12, color: Px.sub)),
      ]);
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.title, required this.period});

  final String title;
  final TrPeriod period;

  @override
  Widget build(BuildContext context) => _Card(
        child: _Progress(
          title: title,
          done: period.done,
          target: period.target,
          line: catchUpText(period),
          sub: plannedText(period),
          good: period.stillNeeded == 0,
        ),
      );
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.month, required this.onTap});

  final TrDay day;
  final TrPeriod month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final result = dayResult(day, month);
    final (fg, bg) = switch (result.tone) {
      TrTone.good => (Px.green, Px.greenSoft),
      TrTone.short => (Px.red, Px.redSoft),
      TrTone.find => (Px.amber, Px.amberSoft),
    };
    final goal = dayGoal(day, month);
    final today = day.when == TrWhen.today;
    return InkWell(
      key: Key('tr_day_${isoDay(day.date)}'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: today ? Px.blueSoft : null,
          border: const Border(bottom: BorderSide(color: Px.line, width: 0.6)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dayLabel(day.date)}${today ? ' · today' : ''}',
                  style: TextStyle(fontWeight: today ? FontWeight.w800 : FontWeight.w600, color: Px.ink)),
              Text(goal > day.target ? 'Target ${day.target} · pick $goal' : 'Target ${day.target}',
                  style: TextStyle(fontSize: 12, color: goal > day.target ? Px.amber : Px.sub)),
              if (day.booked > 0)
                Text('${day.booked} in sale order, not planned',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Px.blue)),
            ]),
          ),
          Text('${day.jobs}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Px.ink)),
          const SizedBox(width: 10),
          Container(
            constraints: const BoxConstraints(minWidth: 92),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
            child: Text(result.text,
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
          ),
          const Icon(Icons.chevron_right_rounded, size: 18, color: Px.muted),
        ]),
      ),
    );
  }
}

/// The TR jobs counted on one day, with their plan.
class _DayJobsSheet extends StatefulWidget {
  const _DayJobsSheet({required this.api, required this.day});

  final TrJobTargetApi api;
  final TrDay day;

  @override
  State<_DayJobsSheet> createState() => _DayJobsSheetState();
}

class _DayJobsSheetState extends State<_DayJobsSheet> {
  late final Future<List<TrJob>> _jobs = _read();

  Future<List<TrJob>> _read() async => [for (final m in await widget.api.jobs(widget.day.date)) TrJob.fromJava(m)];

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: Row(children: [
                Expanded(
                  child: Text('TR jobs · ${dayLabel(widget.day.date)} · ${widget.day.jobs} on the plan'
                      '${widget.day.booked > 0 ? ' · ${widget.day.booked} in sale order' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Px.ink)),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            const Divider(height: 1, color: Px.line),
            Flexible(
              child: FutureBuilder<List<TrJob>>(
                future: _jobs,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('${snap.error}', style: const TextStyle(color: Px.red)),
                    );
                  }
                  final jobs = snap.data ?? const <TrJob>[];
                  if (jobs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No TR job on a plan or in Sale Order for this day.', style: TextStyle(color: Px.sub)),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: jobs.length,
                    separatorBuilder: (_, __) => const Divider(height: 14, color: Px.line),
                    itemBuilder: (_, i) => _JobTile(job: jobs[i]),
                  );
                },
              ),
            ),
          ]),
        ),
      );
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job});

  final TrJob job;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(job.shipment > 1 ? '${job.jobNo} · shipment ${job.shipment}' : job.jobNo, style: const TextStyle(fontWeight: FontWeight.w800, color: Px.ink))),
          Text(job.planNo.isEmpty ? 'Not planned yet' : (job.truck.isEmpty ? 'No truck yet' : job.truck),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: job.planNo.isEmpty ? Px.blue : (job.truck.isEmpty ? Px.amber : Px.sub))),
        ]),
        Text(job.customer, style: const TextStyle(fontSize: 12, color: Px.sub)),
        Text('${job.origin.isEmpty ? '—' : job.origin} → ${job.destination.isEmpty ? '—' : job.destination}',
            style: const TextStyle(fontSize: 12, color: Px.ink)),
        Text('Pickup ${timeLabel(job.pickup)} · Delivery ${timeLabel(job.delivery)}${job.planNo.isEmpty ? '' : ' · ${job.planNo}'}',
            style: const TextStyle(fontSize: 11, color: Px.muted)),
      ]);
}
