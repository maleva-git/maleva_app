import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/features/transaction/salesorder/add/view/salesorderadd_tab.dart';

import 'month_jobs_api.dart';
import 'month_jobs_models.dart';

/// "Jobs by status" for the CEO Sale Orders tab and the Super Admin SO tab (change mjs1-month-jobs-by-status; the web
/// box of the same name): the month's jobs as a coloured bar and status chips, then Employees / Customers / Jobs.
/// One request per month and filter, kept while the screen is open, so switching is instant. Read only.
class MonthJobsCard extends StatefulWidget {
  const MonthJobsCard({super.key, required this.type, this.api, this.filterLabel});

  /// 1 all, 2 with invoice, 3 without invoice (the screen's own filter).
  final int type;
  final String? filterLabel;

  /// For tests; the app uses the registered [MonthJobsApi].
  final MonthJobsApi? api;

  @override
  State<MonthJobsCard> createState() => _MonthJobsCardState();
}

enum _View { employees, customers, jobs }

class _MonthJobsCardState extends State<MonthJobsCard> {
  late final MonthJobsApi _api = widget.api ?? sl<MonthJobsApi>();
  final Map<String, MonthJobs> _cache = {};
  /// owner 2026-11-18: any From - To range, this month first.
  DayRange _range = quickRange(QuickRange.month);
  String? _status;
  _View _view = _View.employees;
  bool _showAll = false;
  bool _loading = false;
  String? _error;

  String get _key => '${widget.type}|${_range.key}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MonthJobsCard old) {
    super.didUpdateWidget(old);
    if (old.type != widget.type) _load();
  }

  Future<void> _load({bool force = false}) async {
    final key = _key;
    if (!force && _cache.containsKey(key)) {
      setState(() => _error = null);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.range(type: widget.type, range: _range);
      if (!mounted) return;
      setState(() => _cache[key] = data);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Month jobs load');
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _choose(DayRange r) {
    setState(() {
      _range = r;
      _status = null;
      _showAll = false;
    });
    _load();
  }

  /// The phone's own From - To calendar (at most a year, last 5 years).
  Future<void> _pickDates() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5, now.month, now.day),
      lastDate: DateTime(now.year, now.month + 1, 0),
      initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
      helpText: 'Jobs from - to',
      saveText: 'Show',
    );
    if (picked == null || !mounted) return;
    final r = DayRange(picked.start, picked.end);
    if (r.days > 366) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Choose at most one year')));
      return;
    }
    _choose(r);
  }

  void _openJob(MonthJob j) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SalesOrdersAdd(saleOrderId: j.id)));

  @override
  Widget build(BuildContext context) {
    final data = _cache[_key];
    final jobs = data?.jobs ?? const <MonthJob>[];
    final statuses = monthStatusCounts(jobs);
    final shown = monthFilter(jobs, status: _status);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBF3)),
        boxShadow: const [BoxShadow(color: Color(0x0F101828), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _header(jobs.length),
        const SizedBox(height: 10),
        _ranges(),
        const SizedBox(height: 12),
        if (_error != null && data == null)
          _errorBox()
        else if (data == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: CircularProgressIndicator()))
        else ...[
          _bar(statuses, jobs.length),
          const SizedBox(height: 10),
          _chips(statuses),
          const SizedBox(height: 12),
          _segments(),
          const SizedBox(height: 8),
          switch (_view) {
            _View.employees => _groups(monthGroups(shown, (j) => j.employee), Icons.badge_rounded),
            _View.customers => _groups(monthGroups(shown, (j) => j.customer), Icons.storefront_rounded),
            _View.jobs => _jobs(shown),
          },
          if (data.cut)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Only the newest 12,000 jobs of this range are shown.',
                  style: TextStyle(fontSize: 11, color: Color(0xFFB54708))),
            ),
        ],
      ]),
    );
  }

  Widget _header(int total) => Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: const Color(0xFFECFDF3), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.donut_large_rounded, size: 20, color: Color(0xFF079455)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Jobs by status', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF101828))),
            Text(
              '${_loading ? 'Loading…' : '$total jobs'}${widget.filterLabel == null ? '' : ' · ${widget.filterLabel}'}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
            ),
          ]),
        ),
        Container(
          decoration: BoxDecoration(color: const Color(0xFFF2F4F7), borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _round(Icons.chevron_left_rounded, 'Earlier', () => _choose(shiftRange(_range, -1))),
            GestureDetector(
              onTap: _pickDates,
              child: Text(rangeLabel(_range), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            _round(Icons.chevron_right_rounded, 'Later', () => _choose(shiftRange(_range, 1))),
          ]),
        ),
      ]);

  /// Quick ranges in one scrolling row, then "Pick dates" for any From - To.
  Widget _ranges() {
    final quick = quickOf(_range);
    Widget chip(String label, bool on, VoidCallback onTap, {IconData? icon}) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: on ? const Color(0xFF079455) : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? const Color(0xFF079455) : const Color(0xFFD0D5DD)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: on ? Colors.white : const Color(0xFF344054)),
                  const SizedBox(width: 4),
                ],
                Text(label,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: on ? Colors.white : const Color(0xFF344054))),
              ]),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final q in QuickRange.values) chip(q.label, quick == q, () => _choose(quickRange(q))),
        chip(quick == null ? rangeLabel(_range) : 'Pick dates', quick == null, _pickDates,
            icon: Icons.date_range_rounded),
      ]),
    );
  }

  Widget _round(IconData icon, String tip, VoidCallback? onTap) => IconButton(
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        iconSize: 20,
        onPressed: onTap,
        icon: Icon(icon),
      );

  /// The month as one bar, each status its share in its colour.
  Widget _bar(List<Count> statuses, int total) {
    if (total == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('No jobs in these dates.', style: TextStyle(color: Color(0xFF98A2B3))),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 12,
        child: Row(children: [
          for (final s in statuses)
            Expanded(
              flex: s.count,
              child: Container(
                color: monthStatusColor(s.name).withValues(alpha: _status == null || _status == s.name ? 1 : 0.25),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _chips(List<Count> statuses) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final s in statuses)
          GestureDetector(
            onTap: () => setState(() {
              _status = _status == s.name ? null : s.name;
              _showAll = false;
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _status == s.name ? monthStatusColor(s.name) : monthStatusColor(s.name).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_status != s.name)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(color: monthStatusColor(s.name), shape: BoxShape.circle),
                  ),
                Text(s.name,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _status == s.name ? Colors.white : const Color(0xFF344054))),
                const SizedBox(width: 6),
                Text('${s.count}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: _status == s.name ? Colors.white : monthStatusColor(s.name))),
              ]),
            ),
          ),
      ]);

  Widget _segments() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFF2F4F7), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final v in _View.values)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  _view = v;
                  _showAll = false;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _view == v ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: _view == v ? const [BoxShadow(color: Color(0x14101828), blurRadius: 4)] : null,
                  ),
                  child: Text(
                    switch (v) { _View.employees => 'Employees', _View.customers => 'Customers', _View.jobs => 'Jobs' },
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _view == v ? const Color(0xFF101828) : const Color(0xFF667085)),
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _groups(List<MonthGroup> groups, IconData icon) {
    final list = _showAll ? groups : groups.take(8).toList();
    return Column(children: [
      for (final g in list) _GroupTile(group: g, icon: icon, onTap: () => _sheet(g)),
      if (groups.length > 8) _more(groups.length),
    ]);
  }

  Widget _jobs(List<MonthJob> jobs) {
    final list = _showAll ? jobs : jobs.take(20).toList();
    return Column(children: [
      for (final j in list) _JobTile(job: j, onTap: () => _openJob(j)),
      if (jobs.length > 20) _more(jobs.length),
      if (jobs.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No jobs.')),
    ]);
  }

  Widget _more(int n) => TextButton(
        onPressed: () => setState(() => _showAll = !_showAll),
        child: Text(_showAll ? 'Show less' : 'Show all $n'),
      );

  /// A person's (or customer's) jobs in a sheet, with the chosen status if any.
  void _sheet(MonthGroup g) {
    final all = _cache[_key]?.jobs ?? const <MonthJob>[];
    final jobs = monthFilter(all,
        status: _status,
        employee: _view == _View.employees ? g.name : null,
        customer: _view == _View.customers ? g.name : null);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
            child: Row(children: [
              Expanded(
                child: Text('${g.name}${_status == null ? '' : ' · $_status'}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
              ),
              Text('${jobs.length} jobs', style: const TextStyle(color: Color(0xFF667085))),
              IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 20), children: [
              for (final j in jobs)
                _JobTile(job: j, onTap: () {
                  Navigator.pop(ctx);
                  _openJob(j);
                }),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _errorBox() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(children: [
          Text(_error ?? '', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD92D20), fontSize: 12)),
          TextButton(onPressed: () => _load(force: true), child: const Text('Try again')),
        ]),
      );
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.icon, required this.onTap});

  final MonthGroup group;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statuses = group.statuses;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFF2F4F7),
            child: Text(_initials(group.name),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF344054))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF101828))),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 6,
                  child: Row(children: [
                    for (final s in statuses) Expanded(flex: s.count, child: Container(color: monthStatusColor(s.name))),
                  ]),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                statuses.take(2).map((s) => '${s.name} ${s.count}').join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Color(0xFF667085)),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Text('${group.total}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF101828))),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFF98A2B3)),
        ]),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty && RegExp(r'[A-Za-z]').hasMatch(p)).toList();
    if (parts.isEmpty) return '?';
    return (parts.length == 1 ? parts.first.substring(0, 1) : parts[0][0] + parts[1][0]).toUpperCase();
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job, required this.onTap});

  final MonthJob job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = monthStatusColor(job.status);
    final d = job.saleDate;
    final day = d != null && d.length >= 10 ? '${d.substring(8, 10)}/${d.substring(5, 7)}' : '';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(12),
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(job.jobNo ?? '${job.id}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF175CD3))),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
              child: Text(job.status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(job.customer, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF344054))),
          Text('${job.employee}${day.isEmpty ? '' : ' · $day'}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF667085))),
        ]),
      ),
    );
  }
}
