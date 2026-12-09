import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'daily_report_api.dart';
import 'daily_report_logic.dart';
import 'daily_report_models.dart';
import 'widgets/daily_report_parts.dart';

/// A member's trend (owner 2026-11-18: performance is the trend, not one day), from the saved reports only
/// (`GET /api/daily-reports/trend`): This week (Monday to today) or This month (1st to today), Malaysia time. The
/// leader opens it for a member ([employeeId]); without one it is the signed-in person's own trend.
class DailyReportTrendPage extends StatefulWidget {
  const DailyReportTrendPage({super.key, this.api, this.employeeId, this.employeeName, this.today});
  final DailyReportApi? api;
  final int? employeeId;
  final String? employeeName;

  /// For tests; the app uses today in Malaysia.
  final String? today;

  @override
  State<DailyReportTrendPage> createState() => _DailyReportTrendPageState();
}

class _DailyReportTrendPageState extends State<DailyReportTrendPage> {
  late final DailyReportApi _api = widget.api ?? sl<DailyReportApi>();
  late final String _today = widget.today ?? malaysiaToday();
  String _range = 'week';
  DrTrend? _trend;
  DrTrendDay? _picked;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final asked = _range;
    final r = asked == 'week' ? weekRange(_today) : monthRange(_today);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final t = await _api.trend(employeeId: widget.employeeId, from: r.from, to: r.to);
      if (mounted && asked == _range) {
        setState(() {
          _trend = t;
          _picked = null;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Daily report trend');
      if (mounted && asked == _range) setState(() => _error = '$e');
    } finally {
      if (mounted && asked == _range) setState(() => _loading = false);
    }
  }

  void _setRange(String range) {
    if (range == _range) return;
    setState(() {
      _range = range;
      _trend = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = _trend;
    final name = widget.employeeName ?? (t != null && widget.employeeId != null ? t.employeeName : null);
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: widget.employeeId == null ? 'My trend' : '${name ?? 'Member'}: trend',
        isTablet: MediaQuery.sizeOf(context).width >= 600,
        showBackButton: true,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
          Wrap(spacing: 8, children: [
            ChoiceChip(
              key: const Key('trend-week'),
              label: const Text('This week'),
              selected: _range == 'week',
              onSelected: (_) => _setRange('week'),
            ),
            ChoiceChip(
              key: const Key('trend-month'),
              label: const Text('This month'),
              selected: _range == 'month',
              onSelected: (_) => _setRange('month'),
            ),
          ]),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) DrNotice(_error!),
          if (t != null) ..._body(context, t),
        ]),
      ),
    );
  }

  List<Widget> _body(BuildContext context, DrTrend t) {
    final mc = context.mc;
    final kinds = trendProblemKinds(t.problemKinds);
    final ratings = [
      for (final k in ratingLabels.keys)
        if ((t.ratings[k] ?? 0) > 0) (k, t.ratings[k]!)
    ];
    final picked = _picked;
    return [
      DrSection(title: '${dateLabel(t.from)} - ${dateLabel(t.to)}', children: [
        for (final line in trendTotalLines(t.totals))
          Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(line)),
      ]),
      DrSection(title: 'Day by day', children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in t.days) _daySquare(context, d, selected: picked?.date == d.date),
        ]),
        if (picked != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('trend-day-detail'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: mc.surface2, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dateLabel(picked.date)} · ${trendDayLabels[picked.status] ?? picked.status}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final line in trendDayLines(picked)) Text(line, style: const TextStyle(fontSize: 13)),
            ]),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Tap a day to see its numbers.', style: TextStyle(fontSize: 12, color: mc.muted)),
          ),
      ]),
      if (kinds.isNotEmpty)
        DrSection(title: 'Problems by type', children: [
          for (final (label, n) in kinds) _countRow(label, n),
        ]),
      if (t.problemPeople.isNotEmpty)
        DrSection(title: 'Most named in problems', children: [
          for (final p in t.problemPeople) _countRow(p.name, p.count),
        ]),
      if (ratings.isNotEmpty)
        DrSection(title: 'Leader ratings', children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final (k, n) in ratings)
              Row(mainAxisSize: MainAxisSize.min, children: [
                DrRatingChip(k),
                const SizedBox(width: 4),
                Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
          ]),
        ]),
    ];
  }

  Widget _countRow(String label, int n) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _daySquare(BuildContext context, DrTrendDay d, {required bool selected}) {
    final mc = context.mc;
    final tone = trendDayTone(d.status);
    final quiet = tone == StatusTone.neutral;
    return Tooltip(
      message: '${dateLabel(d.date)}: ${trendDayLabels[d.status] ?? d.status}',
      child: InkWell(
        key: ValueKey('trend-day-${d.date}'),
        borderRadius: BorderRadius.circular(6),
        onTap: () => setState(() => _picked = selected ? null : d),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: quiet ? mc.surface2 : mc.toneBg(tone),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? mc.toneFg(StatusTone.primary) : Colors.transparent, width: 2),
          ),
          child: Text(
            d.date.length >= 10 ? '${int.tryParse(d.date.substring(8, 10)) ?? ''}' : '',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: quiet ? mc.faint : mc.toneFg(tone)),
          ),
        ),
      ),
    );
  }
}
