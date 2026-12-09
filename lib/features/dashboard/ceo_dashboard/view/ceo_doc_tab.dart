import 'package:maleva/features/dashboard/month_jobs/month_jobs_card.dart';
import 'package:maleva/features/dashboard/month_jobs/month_jobs_models.dart' show monthJobsType;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/theme/tokens.dart';
import 'package:maleva/core/widgets/ui/formats.dart';
import 'package:maleva/features/dashboard/admin_dashboard/overview/view/overview_widgets.dart';

import '../bloc/ceo_dashboard_cubit.dart';
import '../data/ceo_analytics_models.dart';
import '../data/ceo_period.dart';
import 'ceo_charts.dart';
import 'ceo_details_sheet.dart';
import 'ceo_tab_kit.dart';
import 'ceo_widgets.dart';
import 'ceo_look.dart';

/// The lists one document type answers (web `model/docSources.ts`): sale orders or invoices.
class CeoDocSource {
  const CeoDocSource({
    required this.id,
    required this.title,
    required this.noun,
    required this.icon,
    required this.accent,
    required this.list,
    required this.employees,
    required this.customers,
    required this.months,
    required this.invoiceFilter,
  });

  final String id;
  final String title;

  /// `sale orders`, `invoices`.
  final String noun;
  final IconData icon;
  final PanelAccent accent;
  final String list;
  final String employees;
  final String customers;
  final String months;

  /// The With / Without invoice filter applies (sale orders only).
  final bool invoiceFilter;

  static const saleOrders = CeoDocSource(
    id: 'sale',
    title: 'Sale Orders',
    noun: 'sale orders',
    icon: Icons.receipt_long_rounded,
    accent: PanelAccent.emerald,
    list: CeoDetailKind.saleOrders,
    employees: CeoDetailKind.saleOrderEmployees,
    customers: CeoDetailKind.customers,
    months: CeoDetailKind.saleOrderMonths,
    invoiceFilter: true,
  );

  static const invoices = CeoDocSource(
    id: 'invoice',
    title: 'Invoices',
    noun: 'invoices',
    icon: Icons.request_quote_rounded,
    accent: PanelAccent.indigo,
    list: CeoDetailKind.invoices,
    employees: CeoDetailKind.invoiceEmployees,
    customers: CeoDetailKind.invoiceCustomers,
    months: CeoDetailKind.invoiceMonths,
    invoiceFilter: false,
  );
}

enum _DocView {
  employee('By employee', Icons.badge_rounded),
  customer('By customer', Icons.storefront_rounded),
  all('All', Icons.view_list_rounded),
  year('12 months', Icons.bar_chart_rounded);

  const _DocView(this.label, this.icon);

  final String label;
  final IconData icon;
}

const _periodIcons = {
  'TODAY': Icons.today_rounded,
  'YESTERDAY': Icons.history_rounded,
  'WEEK': Icons.date_range_rounded,
  'MONTH': Icons.calendar_month_rounded,
};

/// The CEO Sale Orders / Invoices tab (web `SaleOrdersPanel.tsx`): Today, Yesterday, This week and This
/// month as cards (count and amount; a tap chooses the days), the invoice filter (sale orders), and the
/// chosen days By employee, By customer, All, or the 12 months. A row opens its own list in a sheet.
class CeoDocTab extends StatefulWidget {
  const CeoDocTab({super.key, required this.source});

  final CeoDocSource source;

  @override
  State<CeoDocTab> createState() => _CeoDocTabState();
}

class _CeoDocTabState extends State<CeoDocTab> {
  String _period = 'TODAY';
  _DocView _view = _DocView.employee;
  CeoInvoiceFilter _filter = CeoInvoiceFilter.all;

  CeoDocSource get _src => widget.source;

  /// The invoice parameter, only for sale orders and not for All.
  String? get _invoice => _src.invoiceFilter && _filter != CeoInvoiceFilter.all ? _filter.param : null;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CeoDashboardCubit, CeoDashboardState>(builder: (context, _) {
      final cubit = context.read<CeoDashboardCubit>();
      final periods = CeoSalePeriod.of(cubit.today);
      final chosen = periods.firstWhere((p) => p.key == _period, orElse: () => periods.first);
      final accent = _src.accent;
      for (final p in periods) {
        ceoEnsure(context, _src.list, null, range: p.range, invoice: _invoice);
      }
      final now = cubit.detailsOf(_src.list, null, range: chosen.range, invoice: _invoice).data;

      return CeoTabScroll(children: [
        CeoHero(
          key: Key('ceo_${_src.id}_hero'),
          title: _src.title,
          subtitle: '${chosen.label} · ${ceoSpan(chosen.range)}${_invoice == null ? '' : ' · ${_filter.label}'}',
          icon: _src.icon,
          accent: accent,
          value: now == null ? '…' : Fmt.rm(now.total),
          sub: now == null ? ' ' : '${ceoCount(now.count)} ${_src.noun}',
          chart: _trend(cubit),
        ),
        const SizedBox(height: 12),
        CeoGrid(columns: 2, spacing: 10, children: [
          for (final p in periods) _periodCard(cubit, p, accent),
        ]),
        if (_src.invoiceFilter) ...[
          const SizedBox(height: 12),
          CeoChips(
            key: const Key('ceo_invoice_filter'),
            options: [for (final f in CeoInvoiceFilter.values) f.label],
            selected: _filter.index,
            color: accent.strong,
            onChanged: (i) => setState(() => _filter = CeoInvoiceFilter.values[i]),
          ),
        ],
        const SizedBox(height: 10),
        CeoChips(
          key: Key('ceo_${_src.id}_view'),
          options: [for (final v in _DocView.values) v.label],
          icons: [for (final v in _DocView.values) v.icon],
          selected: _view.index,
          color: AppTokens.brandGradientStart,
          onChanged: (i) => setState(() => _view = _DocView.values[i]),
        ),
        const SizedBox(height: 12),
        switch (_view) {
          _DocView.employee => _breakdown(cubit, chosen, _src.employees, 'Employees', Icons.badge_rounded),
          _DocView.customer => _breakdown(cubit, chosen, _src.customers, 'Customers', Icons.storefront_rounded),
          _DocView.all => _all(cubit, chosen),
          _DocView.year => _year(cubit),
        },
        // mjs1 (owner 2026-11-18): the month's jobs by status, employee and customer - sale orders only
        if (_src.invoiceFilter) ...[
          const SizedBox(height: 14),
          MonthJobsCard(
            key: const Key('ceo_month_jobs'),
            type: monthJobsType(
                withInvoice: _filter == CeoInvoiceFilter.withInvoice,
                withoutInvoice: _filter == CeoInvoiceFilter.withoutInvoice),
            filterLabel: _filter == CeoInvoiceFilter.all ? null : _filter.label,
          ),
        ],
      ]);
    });
  }

  Widget _periodCard(CeoDashboardCubit cubit, CeoSalePeriod p, PanelAccent accent) {
    final s = cubit.detailsOf(_src.list, null, range: p.range, invoice: _invoice);
    final d = s.data;
    return CeoSelectCard(
      key: Key('ceo_${_src.id}_period_${p.key}'),
      label: p.label,
      value: d != null ? ceoCount(d.count) : (s.error != null ? '—' : '…'),
      sub: d != null ? Fmt.rm(d.total) : (s.error != null ? 'Could not load' : ' '),
      icon: _periodIcons[p.key] ?? Icons.event_rounded,
      color: accent.strong,
      selected: p.key == _period,
      onTap: () => setState(() => _period = p.key),
    );
  }

  /// The 12 months as the web's green bars inside the top card (one request, shared with the "12 months" view).
  Widget? _trend(CeoDashboardCubit cubit) {
    final today = Fmt.ymd(cubit.today);
    final range = (today, today);
    ceoEnsure(context, _src.months, null, range: range, invoice: _invoice);
    final d = cubit.detailsOf(_src.months, null, range: range, invoice: _invoice).data;
    if (d == null || d.rows.length < 2) return null;
    final oldestFirst = d.rows.reversed.toList();
    return CeoMonthBars(
      key: Key('ceo_${_src.id}_trend'),
      compact: true,
      names: [for (final r in oldestFirst) r.title],
      amounts: [for (final r in oldestFirst) r.amount],
      counts: [for (final r in oldestFirst) ceoJobsOf(r)],
      noun: _src.noun,
    );
  }

  /// The top people / customers of the chosen days as a donut (the rest as "Others"); a slice opens its list.
  Widget _shareDonut(CeoDetails d, {required bool byCount, required ValueChanged<CeoDetailRow> onTap}) {
    double valueOf(CeoDetailRow r) => byCount ? ceoJobsOf(r).toDouble() : r.amount;
    const keep = 5;
    final top = d.rows.take(keep).toList();
    final rest = d.rows.skip(keep).toList();
    final others = rest.fold<double>(0, (a, r) => a + r.amount);
    return CeoDonut(
      key: Key('ceo_${_src.id}_donut'),
      total: d.rows.fold<double>(0, (a, r) => a + r.amount),
      centerLabel: byCount ? 'By employee' : 'By customer',
      slices: [
        for (var i = 0; i < top.length; i++)
          CeoSlice(
            label: top[i].title.isEmpty ? '#${top[i].id}' : top[i].title,
            amount: top[i].amount,
            color: CeoChartColors.series[i % CeoChartColors.series.length],
          ),
        if (others > 0) CeoSlice(label: 'Others (${rest.length})', amount: others, color: CeoChartColors.other),
      ],
      onTap: (i) {
        if (i < top.length && valueOf(top[i]) >= 0) onTap(top[i]);
      },
    );
  }

  /// Employees (most documents first) or customers (most money first) of the chosen days.
  Widget _breakdown(CeoDashboardCubit cubit, CeoSalePeriod p, String kind, String title, IconData icon) {
    final accent = _src.accent;
    final invoice = _invoice;
    ceoEnsure(context, kind, null, range: p.range, invoice: invoice);
    final s = cubit.detailsOf(kind, null, range: p.range, invoice: invoice);
    final drill = ceoDrillOf(kind, invoice: invoice);
    final byCount = kind == _src.employees;
    return CeoPanel(
      title: title,
      subtitle: s.data == null
          ? p.label
          : '${ceoCount(s.data!.rows.length)} ${title.toLowerCase()} · ${p.label} · tap for their ${_src.noun}',
      icon: icon,
      accent: accent,
      child: CeoListState(
        state: s,
        empty: 'No ${_src.noun} in these days',
        onRetry: () => cubit.loadDetails(kind, null, range: p.range, invoice: invoice, force: true),
        builder: (d) {
          final top = d.rows.isEmpty ? 0.0 : (byCount ? ceoJobsOf(d.rows.first).toDouble() : d.rows.first.amount);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (d.rows.length > 1) ...[
              _shareDonut(d, byCount: byCount, onTap: (row) {
                if (drill != null && drill.allowsRow(row)) drill.open(context, row, accent: accent, range: p.range);
              }),
              const CeoSubheading('Ranking', hint: 'Tap for the list'),
            ],
            for (final row in d.rows)
              RankRow(
                key: Key('ceo_${_src.id}_${byCount ? 'emp' : 'cus'}_${row.id}'),
                lead: CeoRankBadge(text: row.reference, accent: accent),
                title: row.title.isEmpty ? '#${row.id}' : row.title,
                subtitle: byCount ? null : '${row.subtitle} · ${ceoShare(row.amount, d.total)}',
                value: byCount ? '${ceoCount(ceoJobsOf(row))} ${_src.noun}' : Fmt.rm(row.amount),
                trailingSub: byCount
                    ? Text(Fmt.rm(row.amount),
                        maxLines: 1, style: AppTypography.badgeText(color: accent.strong, fontWeight: FontWeight.w700))
                    : null,
                fraction: top <= 0 ? 0 : (byCount ? ceoJobsOf(row) / top : row.amount / top).clamp(0.0, 1.0),
                color: accent.end,
                onTap: drill != null && drill.allowsRow(row)
                    ? () => drill.open(context, row, accent: accent, range: p.range)
                    : null,
              ),
            CeoShowing(details: d),
          ]);
        },
      ),
    );
  }

  /// Every document of the chosen days, newest first.
  Widget _all(CeoDashboardCubit cubit, CeoSalePeriod p) {
    final accent = _src.accent;
    final s = cubit.detailsOf(_src.list, null, range: p.range, invoice: _invoice);
    return CeoPanel(
      title: 'All ${_src.noun}',
      subtitle: '${p.label} · newest first',
      icon: Icons.view_list_rounded,
      accent: accent,
      child: CeoListState(
        state: s,
        empty: 'No ${_src.noun} in these days',
        onRetry: () => cubit.loadDetails(_src.list, null, range: p.range, invoice: _invoice, force: true),
        builder: (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < d.rows.length; i++)
            CeoDetailRowTile(row: d.rows[i], accent: accent, last: i == d.rows.length - 1),
          CeoShowing(details: d, noun: _src.noun),
        ]),
      ),
    );
  }

  /// The 12 months exactly as the web `SaleOrderYear.tsx`: four figures (12-month revenue, orders, peak month,
  /// average), the month table (month, count, amount, a thin bar against the peak; a month opens its customers),
  /// "Customers, 12 months", then the green bars.
  Widget _year(CeoDashboardCubit cubit) {
    final accent = _src.accent;
    final today = Fmt.ymd(cubit.today);
    final range = (today, today);
    final invoice = _invoice;
    ceoEnsure(context, _src.months, null, range: range, invoice: invoice);
    final s = cubit.detailsOf(_src.months, null, range: range, invoice: invoice);
    final countLabel = _src.invoiceFilter ? 'Orders' : 'Invoices';
    void openCustomers(String label, (String, String)? r) {
      if (r == null) return;
      showCeoDetails(context,
          kind: _src.customers,
          label: '$label · customers',
          accent: accent,
          range: r,
          invoice: _src.invoiceFilter ? invoice : null);
    }

    return CeoPanel(
      title: _src.title,
      subtitle: 'Last 12 months to ${ceoSpan(range)}${invoice == null ? '' : ' · ${_filter.label}'}',
      icon: Icons.bar_chart_rounded,
      accent: accent,
      child: CeoListState(
        state: s,
        empty: 'No ${_src.noun} in the last 12 months.',
        onRetry: () => cubit.loadDetails(_src.months, null, range: range, invoice: invoice, force: true),
        builder: (d) {
          final oldestFirst = d.rows.reversed.toList();
          final peak = d.rows.reduce((a, r) => r.amount > a.amount ? r : a);
          final oldest = ceoMonthRange(d.rows.last.reference);
          final newest = ceoMonthRange(d.rows.first.reference);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // the four figures on the web's soft indigo → emerald strip
            Container(
              key: Key('ceo_${_src.id}_year_stats'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0E7FF)),
                gradient: const LinearGradient(colors: [Color(0xFFF2F4FF), Colors.white, Color(0xFFF0FBF6)]),
              ),
              child: CeoGrid(columns: MediaQuery.sizeOf(context).width >= 600 ? 4 : 2, spacing: 8, children: [
                _YearStat(
                    icon: Icons.date_range_rounded,
                    label: '12-month revenue',
                    value: Fmt.rm(d.total),
                    tone: const Color(0xFF4F46E5)),
                _YearStat(
                    icon: Icons.tag_rounded,
                    label: countLabel,
                    value: ceoCount(d.count),
                    tone: const Color(0xFF059669)),
                _YearStat(
                    icon: Icons.emoji_events_rounded,
                    label: 'Peak month',
                    value: peak.amount > 0 ? peak.title : '—',
                    tone: const Color(0xFFF59E0B)),
                _YearStat(
                    icon: Icons.trending_up_rounded,
                    label: _src.invoiceFilter ? 'Avg / job' : 'Avg / invoice',
                    value: Fmt.rm(d.count == 0 ? 0 : d.total / d.count),
                    tone: const Color(0xFF7C3AED)),
              ]),
            ),
            const SizedBox(height: 8),
            // the month table
            Container(
              key: Key('ceo_${_src.id}_year_table'),
              decoration:
                  BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: CeoLook.slate100)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: CeoLook.slate100))),
                  child: Row(children: [
                    Expanded(child: Text('MONTH', style: _head)),
                    SizedBox(
                        width: 60, child: Text(countLabel.toUpperCase(), textAlign: TextAlign.right, style: _head)),
                    SizedBox(width: 112, child: Text('AMOUNT', textAlign: TextAlign.right, style: _head)),
                  ]),
                ),
                for (final row in d.rows)
                  InkWell(
                    key: Key('ceo_${_src.id}_month_${row.reference}'),
                    onTap: ceoMonthRange(row.reference) == null
                        ? null
                        : () => openCustomers(row.title, ceoMonthRange(row.reference)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 5, 12, 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(
                            child: Text(row.title,
                                style: AppTypography.badgeText(color: CeoLook.slate700, fontWeight: FontWeight.w600)
                                    .copyWith(fontSize: 12)),
                          ),
                          SizedBox(
                            width: 60,
                            child: Text(ceoCount(ceoJobsOf(row)),
                                textAlign: TextAlign.right,
                                style:
                                    AppTypography.badgeText(color: const Color(0xFF047857), fontWeight: FontWeight.w700)
                                        .copyWith(fontSize: 12)),
                          ),
                          SizedBox(
                            width: 112,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(Fmt.rm(row.amount),
                                  style: AppTypography.badgeText(color: CeoLook.slate900, fontWeight: FontWeight.w900)
                                      .copyWith(fontSize: 12)),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 2),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 3,
                            child: Stack(children: [
                              const Positioned.fill(child: ColoredBox(color: CeoLook.slate100)),
                              FractionallySizedBox(
                                widthFactor: peak.amount <= 0 ? 0.02 : (row.amount / peak.amount).clamp(0.02, 1.0),
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                      gradient: LinearGradient(colors: [Color(0xFF34D399), Color(0xFF059669)])),
                                  child: SizedBox.expand(),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                InkWell(
                  key: Key('ceo_${_src.id}_year_customers'),
                  onTap: oldest == null || newest == null
                      ? null
                      : () => openCustomers('12 months', (oldest.$1, newest.$2)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: CeoLook.slate100))),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.people_alt_outlined, size: 13, color: Color(0xFF047857)),
                      const SizedBox(width: 4),
                      Text('Customers, 12 months',
                          style: AppTypography.badgeText(color: const Color(0xFF047857), fontWeight: FontWeight.w700)
                              .copyWith(fontSize: 12)),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            CeoMonthBars(
              key: Key('ceo_${_src.id}_month_bars'),
              names: [for (final r in oldestFirst) r.title],
              amounts: [for (final r in oldestFirst) r.amount],
              counts: [for (final r in oldestFirst) ceoJobsOf(r)],
              noun: _src.noun,
              onMonth: (i) => openCustomers(oldestFirst[i].title, ceoMonthRange(oldestFirst[i].reference)),
            ),
          ]);
        },
      ),
    );
  }

  TextStyle get _head => AppTypography.badgeText(color: CeoLook.slate400, fontWeight: FontWeight.w900)
      .copyWith(fontSize: 10, letterSpacing: 0.6);
}

/// One figure of the web 12-month strip: a coloured square icon, a small grey label, the value.
class _YearStat extends StatelessWidget {
  const _YearStat({required this.icon, required this.label, required this.value, required this.tone});

  final IconData icon;
  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.badgeText(color: CeoLook.slate400, fontWeight: FontWeight.w800)
                    .copyWith(fontSize: 9)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  maxLines: 1,
                  style: AppTypography.badgeText(color: CeoLook.slate900, fontWeight: FontWeight.w900)
                      .copyWith(fontSize: 12)),
            ),
          ]),
        ),
      ]);
}
