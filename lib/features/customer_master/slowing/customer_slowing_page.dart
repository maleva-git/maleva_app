import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'slowing_models.dart';

/// Customers booking less (customer slowing warning v1, change `customer-slowing-warning`): regular customers whose
/// last 3 months are 60% of their normal or lower, most jobs missing first, from the same Java API as the web page.
/// The Monday notice opens here. Read only: it changes no customer.
class CustomerSlowingPage extends StatefulWidget {
  const CustomerSlowingPage({super.key, this.api});

  /// For tests; the app uses the registered [CustomerApi].
  final CustomerApi? api;

  @override
  State<CustomerSlowingPage> createState() => _CustomerSlowingPageState();
}

class _CustomerSlowingPageState extends State<CustomerSlowingPage> {
  late final CustomerApi _api = widget.api ?? sl<CustomerApi>();
  SlowingPage? _page;
  String? _error;
  bool _loading = true;
  SlowingLevel? _level;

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
      final page = SlowingPage.fromJava(await _api.slowing());
      if (mounted) setState(() => _page = page);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer slowing load');
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Px.page,
        appBar: CustomGradientAppBar(
          title: 'Customers Booking Less',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: RefreshIndicator(onRefresh: _load, child: _body()),
      );

  Widget _body() {
    if (_loading && _page == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _page == null) {
      return ListView(children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Px.red)),
        ),
      ]);
    }
    final page = _page ?? const SlowingPage();
    final rows = rowsAt(page.rows, _level);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        _summary(page),
        const SizedBox(height: 8),
        _chips(page.rows),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No customer at this level.', textAlign: TextAlign.center, style: TextStyle(color: Px.sub)),
          ),
        for (final c in rows) _SlowingCard(c: c),
      ],
    );
  }

  Widget _summary(SlowingPage p) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(slowingSummary(p), style: const TextStyle(fontWeight: FontWeight.w700, color: Px.ink)),
          const SizedBox(height: 4),
          Text('${p.scored} regular customers checked · ${dayText(p.asOf)}',
              style: const TextStyle(fontSize: 12, color: Px.sub)),
          const SizedBox(height: 4),
          const Text(
            'Listed when the last 3 months are 60% of normal or lower. About half pick up again by themselves: '
            'please call and ask what changed.',
            style: TextStyle(fontSize: 11, color: Px.muted),
          ),
        ]),
      );

  Widget _chips(List<SlowingCustomer> all) {
    Widget chip(String label, SlowingLevel? level) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: _level == level,
            onSelected: (_) => setState(() => _level = level),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip('All (${all.length})', null),
        for (final l in SlowingLevel.values) chip('${levelLabel(l)} (${rowsAt(all, l).length})', l),
      ]),
    );
  }
}

class _SlowingCard extends StatelessWidget {
  const _SlowingCard({required this.c});

  final SlowingCustomer c;

  (Color, Color) get _tone => switch (c.level) {
        SlowingLevel.high => (Px.red, Px.redSoft),
        SlowingLevel.medium => (Px.amber, Px.amberSoft),
        SlowingLevel.low => (Px.sub, Px.soft),
      };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _tone;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, color: Px.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
            child: Text(levelLabel(c.level), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${paceText(c)} · ${one(c.missingPerMonth)} missing',
            style: const TextStyle(fontWeight: FontWeight.w600, color: Px.red)),
        const SizedBox(height: 2),
        Text('Last job ${dayText(c.lastJobDate)} (${c.daysSinceLastJob} days ago) · ${c.jobsLast28Days} in the last 28 days',
            style: const TextStyle(fontSize: 12, color: Px.sub)),
        if (c.jobTypeDropped != null && c.jobTypeDropped!.isNotEmpty)
          Text('Dropped: ${c.jobTypeDropped}', style: const TextStyle(fontSize: 12, color: Px.sub)),
        Text('Handled by: ${c.handledByName ?? 'Not set'}', style: const TextStyle(fontSize: 12, color: Px.sub)),
      ]),
    );
  }
}
