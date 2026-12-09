import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-11" for [by] months from [now] (0 = this month, -1 = last month).
String trMonthOf(int by, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = DateTime(n.year, n.month + by, 1);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

/// "Nov 2026"
String trMonthLabel(String month) {
  final m = int.tryParse(month.length >= 7 ? month.substring(5, 7) : '') ?? 0;
  return m >= 1 && m <= 12 ? '${_months[m - 1]} ${month.substring(0, 4)}' : month;
}

/// "90%" of [n] out of [of]; 0% when there are none.
String trPct(int n, int of) => '${of > 0 ? (100 * n / of).round() : 0}%';

/// TR fill accuracy (cc-04; the web's "TR fill" line on the Charges check card): one month of TR fills against the
/// jobs' rates now - overall, by source, filled and kept, Undo, out-of-date quotation warnings and the weakest routes.
/// On the Super Admin / CEO Sale Orders tab. Read only; hidden until the owner ran cc-04.
class TrFillAccuracyCard extends StatefulWidget {
  const TrFillAccuracyCard({super.key, this.api, this.now});

  /// For tests; the app uses the registered [QuotedPricesApi].
  final QuotedPricesApi? api;
  final DateTime? now;

  @override
  State<TrFillAccuracyCard> createState() => _TrFillAccuracyCardState();
}

class _TrFillAccuracyCardState extends State<TrFillAccuracyCard> {
  QuotedPricesApi? get _api =>
      widget.api ?? (sl.isRegistered<QuotedPricesApi>() ? sl<QuotedPricesApi>() : null);
  final Map<String, TrReport> _cache = {};
  int _by = 0;
  String? _error;

  String get _month => trMonthOf(_by, now: widget.now);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final month = _month;
    final api = _api;
    if (_cache.containsKey(month) || api == null) return;
    setState(() => _error = null);
    try {
      final r = await api.trFillReport(month);
      if (!mounted) return;
      setState(() => _cache[month] = r);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'TR fill accuracy');
      if (mounted) setState(() => _error = 'Could not load the TR fill accuracy.');
    }
  }

  void _go(int step) {
    setState(() => _by += step);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final r = _cache[_month];
    // before cc-04 nothing is logged: no card
    if (_api == null || _cache.values.any((x) => !x.ready)) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('tr_fill_accuracy'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBF3)),
        boxShadow: const [BoxShadow(color: Color(0x0F101828), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.local_shipping_rounded, size: 18, color: Color(0xFF047857)),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('TR fill accuracy',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF101828))),
          ),
          IconButton(
            tooltip: 'Earlier month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => _go(-1),
          ),
          Text(trMonthLabel(_month), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF344054))),
          IconButton(
            tooltip: 'Later month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: _by >= 0 ? null : () => _go(1),
          ),
        ]),
        const SizedBox(height: 6),
        if (r == null && _error != null)
          Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFB42318)))
        else if (r == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CircularProgressIndicator()))
        else if (r.jobs == 0)
          const Text('No TR job saved with a fill this month.', style: TextStyle(fontSize: 12, color: Color(0xFF667085)))
        else
          ..._body(r),
      ]),
    );
  }

  List<Widget> _body(TrReport r) => [
        Text("The rate it gave is the job's rate on ${trPct(r.right, r.jobs)} of ${r.jobs} TR jobs",
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF064E3B))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (r.quotationJobs > 0) _tile('From the quotation', '${trPct(r.quotationRight, r.quotationJobs)} of ${r.quotationJobs}'),
          if (r.pastJobs > 0) _tile('From the last jobs', '${trPct(r.pastRight, r.pastJobs)} of ${r.pastJobs}'),
          if (r.filled > 0) _tile('Filled and kept', '${trPct(r.filledRight, r.filled)} of ${r.filled}'),
          _tile('Undo', '${r.undone}'),
          _tile('Offered only', '${r.shownOnly}'),
        ]),
        if (r.warnings > 0) ...[
          const SizedBox(height: 10),
          Text(
            'Quotation out of date? ${r.warnings} jobs where the last jobs were billed another rate: '
            'billed rate kept on ${r.warningsBilledRight}, quoted rate on ${r.warningsQuotedRight}.',
            style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
          ),
        ],
        if (r.worst.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('Weakest routes', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF344054))),
          for (final w in r.worst)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(
                  child: Text('${w.route.isEmpty ? '?' : w.route} · ${w.truck}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475467)), overflow: TextOverflow.ellipsis),
                ),
                Text('${w.right}/${w.jobs} right', style: const TextStyle(fontSize: 12, color: Color(0xFFB42318))),
              ]),
            ),
        ],
      ];

  Widget _tile(String label, String value) => Container(
        constraints: const BoxConstraints(minWidth: 120),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF667085))),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF101828))),
        ]),
      );
}
