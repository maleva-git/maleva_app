import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/utils/system_helpers.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/searchable_picker_field.dart';
import 'package:maleva/features/dashboard/ceo_dashboard/view/ceo_look.dart';
import 'package:maleva/features/notifications/notification_bell.dart';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_dashboard_page.dart' show WarehouseHomePanel, WarehouseHomePanelState;

import '../bloc/gm_dashboard_cubit.dart';
import '../data/gm_invoice_api.dart';
import '../data/gm_invoice_models.dart';
import 'package:maleva/core/widgets/app_bar_more_menu.dart';

const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _blue = Color(0xFF2563EB);
const _violet = Color(0xFF7C3AED);
const _teal = Color(0xFF0D9488);
const _orange = Color(0xFFEA580C);

final _money = NumberFormat('#,##0.00', 'en_US');
final _count = NumberFormat('#,##0', 'en_US');
final _day = DateFormat('dd/MM/yyyy');
final _monthTitle = DateFormat('MMMM yyyy');

/// `RM 1,234.50`.
String gmRm(double v) => 'RM ${_money.format(v)}';

/// `98.5k`, `1.2M` for the chart axis.
String gmCompact(double v) {
  final a = v.abs();
  if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(a >= 1e7 ? 0 : 1)}M';
  if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(a >= 1e4 ? 0 : 1)}k';
  return v.toStringAsFixed(0);
}

/// Change against the period before, or null when there is nothing to compare with.
double? gmChange(double now, double before) => before == 0 ? null : (now - before) / before.abs() * 100;

/// The GM dashboard (role 2000; Super Admin too), change `gm-invoice-dashboard`: customer invoices this month and
/// this year beside the period before, invoices by month against last year, top customers, and a search by invoice
/// number or customer whose rows open the invoice PDF. Every tile, bar and customer fills the search below.
class GmDashboardPage extends StatefulWidget {
  const GmDashboardPage({super.key, this.api, this.clock, this.warehouseApi});

  /// For tests; the app uses the registered one.
  final GmInvoiceApi? api;

  /// For tests: the Warehouse tab's api (null = the registered one).
  final WarehouseStockApi? warehouseApi;
  final DateTime Function()? clock;

  @override
  State<GmDashboardPage> createState() => _GmDashboardPageState();
}

class _GmDashboardPageState extends State<GmDashboardPage> {
  late final GmDashboardCubit _cubit = GmDashboardCubit(widget.api ?? sl<GmInvoiceApi>(), clock: widget.clock)..load();
  final _scroll = ScrollController();
  final _searchKey = GlobalKey();

  /// Owner 2026-12-09: Invoices | Warehouse (stock in + stored cargo + the board, every port).
  bool _warehouse = false;
  final _warehousePanel = GlobalKey<WarehouseHomePanelState>();

  @override
  void dispose() {
    _cubit.close();
    _scroll.dispose();
    super.dispose();
  }

  /// Runs [show], then scrolls to the list.
  void _toList(Future<void> Function() show) {
    show();
    final ctx = _searchKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        backgroundColor: CeoLook.slate50,
        appBar: CustomGradientAppBar(
          title: 'GM',
          isTablet: isTablet,
          actions: [
            NotificationBellButton(isTablet: isTablet),
            // owner 2026-12-04: the GM files and reads incident reports (same IR screen as the other dashboards)
            IrReportButton(isTablet: isTablet),
            // Logout in the ⋮ menu, as on every dashboard (owner 2026-12-04)
        AppBarMoreMenu(isTablet: isTablet, showBluetooth: false, showTestPrint: false),
            if (isTablet) const SizedBox(width: 8),
          ],
        ),
        body: Column(children: [
          _GmTabs(warehouse: _warehouse, onChanged: (w) => setState(() => _warehouse = w)),
          Expanded(child: _warehouse ? _warehouseTab(isTablet) : _invoicesTab(isTablet)),
        ]),
      ),
    );
  }

  /// The Warehouse tab: the same job search, Stock in, Stored cargo and board as the warehouse home.
  Widget _warehouseTab(bool isTablet) => RefreshIndicator(
        onRefresh: () async => _warehousePanel.currentState?.reload(),
        child: ListView(
          key: const Key('gm_warehouse_tab'),
          padding: EdgeInsets.all(isTablet ? 20 : 12),
          children: [
            WarehouseHomePanel(
              key: _warehousePanel,
              api: widget.warehouseApi ?? sl<WarehouseStockApi>(),
              testApi: widget.warehouseApi,
            ),
            const SizedBox(height: 24),
          ],
        ),
      );

  Widget _invoicesTab(bool isTablet) => BlocBuilder<GmDashboardCubit, GmDashboardState>(
          builder: (context, st) {
            if (st.forbidden) return const _GmOnlyNotice();
            final s = st.summary;
            return RefreshIndicator(
              onRefresh: _cubit.load,
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.all(isTablet ? 20 : 12),
                children: [
                  _MonthBar(
                    month: st.month,
                    loading: st.summaryLoading,
                    canGoNext: _cubit.canGoNext,
                    onMove: _cubit.moveMonth,
                  ),
                  const SizedBox(height: 12),
                  if (s == null && st.summaryError != null)
                    _Message(text: st.summaryError!, error: true)
                  else if (s == null)
                    const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                  else ...[
                    _Tiles(
                      summary: s,
                      monthName: _monthTitle.format(st.month),
                      isTablet: isTablet,
                      onOpen: (t, label) =>
                          _toList(() => _cubit.showRange(t.from ?? st.month, t.to ?? st.month, label)),
                    ),
                    const SizedBox(height: 12),
                    _ChartCard(
                      year: s.year,
                      months: s.months,
                      onOpenMonth: (m) => _toList(() => _cubit.showMonthOfYear(s.year, m)),
                    ),
                    const SizedBox(height: 12),
                    _TopCustomersCard(
                      monthName: _monthTitle.format(st.month),
                      year: s.year,
                      thisMonth: s.topCustomersThisMonth,
                      thisYear: s.topCustomers,
                      onOpen: (c) => _toList(() => _cubit.showCustomer(c.customerId, c.customerName)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _CustomerHealthCard(
                    report: st.customers,
                    loading: st.customersLoading,
                    error: st.customersError,
                    onOpen: (c) => _toList(() => _cubit.showCustomer(c.customerId, c.name)),
                  ),
                  const SizedBox(height: 12),
                  KeyedSubtree(key: _searchKey, child: _SearchCard(state: st, cubit: _cubit)),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
}

/// Invoices | Warehouse at the top of the GM dashboard.
class _GmTabs extends StatelessWidget {
  const _GmTabs({required this.warehouse, required this.onChanged});

  final bool warehouse;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: SegmentedButton<bool>(
          key: const Key('gm_tabs'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.receipt_long_outlined), label: Text('Invoices')),
            ButtonSegment(value: true, icon: Icon(Icons.warehouse_outlined), label: Text('Warehouse')),
          ],
          selected: {warehouse},
          onSelectionChanged: (v) => onChanged(v.first),
        ),
      );
}

class _GmOnlyNotice extends StatelessWidget {
  const _GmOnlyNotice();

  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_outline_rounded, size: 44, color: CeoLook.slate300),
            SizedBox(height: 12),
            Text('GM dashboard', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: CeoLook.slate800)),
            SizedBox(height: 6),
            Text('Only the GM and Super Admin can open this dashboard.',
                textAlign: TextAlign.center, style: TextStyle(color: CeoLook.slate500)),
          ]),
        ),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: error ? const Color(0xFFE11D48) : CeoLook.slate400)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.accent, required this.child, this.subtitle, this.action});

  final String title;
  final String? subtitle;
  final Color accent;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: CeoLook.card(),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 4,
              height: 16,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(99)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CeoLook.slate800)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: CeoLook.slate500)),
                  ),
              ]),
            ),
            if (action != null) action!,
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

/// Two choices side by side, as the web's small toggles.
class _Toggle<T> extends StatelessWidget {
  const _Toggle({required this.value, required this.options, required this.onChanged});

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: CeoLook.slate50,
          border: Border.all(color: CeoLook.slate200),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final e in options.entries)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => onChanged(e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: e.key == value ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: e.key == value ? CeoLook.cardShadow : null,
                ),
                child: Text(e.value,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: e.key == value ? CeoLook.slate900 : CeoLook.slate500)),
              ),
            ),
        ]),
      );
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.month, required this.loading, required this.canGoNext, required this.onMove});

  final DateTime month;
  final bool loading;
  final bool canGoNext;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) => Container(
        decoration: CeoLook.card(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(children: [
          IconButton(
            key: const Key('gm_month_back'),
            tooltip: 'Month before',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => onMove(-1),
          ),
          Expanded(
            child: Column(children: [
              Text(_monthTitle.format(month),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CeoLook.slate900)),
              const Text('Customer invoices · amounts in RM', style: TextStyle(fontSize: 11, color: CeoLook.slate500)),
            ]),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          IconButton(
            key: const Key('gm_month_next'),
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: canGoNext ? () => onMove(1) : null,
          ),
        ]),
      );
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.summary, required this.monthName, required this.isTablet, required this.onOpen});

  final GmSummary summary;
  final String monthName;
  final bool isTablet;
  final void Function(GmTotals totals, String label) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final tiles = [
      _Tile(
          label: 'This month',
          caption: monthName,
          t: s.thisMonth,
          before: s.lastMonth,
          beforeLabel: 'last month',
          color: _blue,
          onTap: () => onOpen(s.thisMonth, monthName)),
      _Tile(
          label: 'Last month',
          caption: 'The month before',
          t: s.lastMonth,
          color: CeoLook.slate400,
          onTap: () => onOpen(s.lastMonth, 'Last month')),
      _Tile(
          label: 'This year',
          caption: '${s.year}',
          t: s.thisYear,
          before: s.lastYear,
          beforeLabel: 'last year',
          color: _violet,
          onTap: () => onOpen(s.thisYear, '${s.year}')),
      _Tile(
          label: 'Last year',
          caption: '${s.year - 1}',
          t: s.lastYear,
          color: CeoLook.slate400,
          onTap: () => onOpen(s.lastYear, '${s.year - 1}')),
    ];
    final perRow = isTablet ? 4 : 2;
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * (perRow - 1)) / perRow;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.caption,
    required this.t,
    required this.color,
    required this.onTap,
    this.before,
    this.beforeLabel = '',
  });

  final String label;
  final String caption;
  final GmTotals t;
  final GmTotals? before;
  final String beforeLabel;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final change = before == null ? null : gmChange(t.amount, before!.amount);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          decoration: CeoLook.card(),
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: CeoLook.slate500)),
              ),
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ]),
            Text(caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: CeoLook.slate400)),
            const SizedBox(height: 6),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: _count.format(t.invoices),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: CeoLook.slate900)),
              TextSpan(
                  text: t.invoices == 1 ? '  invoice' : '  invoices',
                  style: const TextStyle(fontSize: 11, color: CeoLook.slate500)),
            ])),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(gmRm(t.amount),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: CeoLook.slate700)),
            ),
            const SizedBox(height: 4),
            Text('${_count.format(t.customers)} ${t.customers == 1 ? 'customer' : 'customers'}',
                style: const TextStyle(fontSize: 11, color: CeoLook.slate500)),
            if (before != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: change == null
                    ? Text('No $beforeLabel to compare',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: CeoLook.slate400))
                    : _ChangeText(pct: change, suffix: ' vs $beforeLabel', decimals: 1, colourFrom: 0),
              ),
          ]),
        ),
      ),
    );
  }
}

enum _Measure { amount, count }

class _ChartCard extends StatefulWidget {
  const _ChartCard({required this.year, required this.months, required this.onOpenMonth});

  final int year;
  final List<GmMonthPoint> months;
  final ValueChanged<int> onOpenMonth;

  @override
  State<_ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends State<_ChartCard> {
  _Measure _measure = _Measure.amount;

  double _now(GmMonthPoint m) => _measure == _Measure.amount ? m.amount : m.invoices.toDouble();
  double _before(GmMonthPoint m) => _measure == _Measure.amount ? m.lastYearAmount : m.lastYearInvoices.toDouble();
  String _show(double v) => _measure == _Measure.amount ? gmRm(v) : '${_count.format(v)} invoices';

  @override
  Widget build(BuildContext context) {
    final months = widget.months;
    final peak = months.fold<double>(0, (p, m) => [p, _now(m), _before(m)].reduce((a, b) => a > b ? a : b));
    return _Card(
      title: 'Invoices by month · ${widget.year}',
      subtitle: 'Dark ${widget.year}, light ${widget.year - 1}. Tap a month to list its invoices.',
      accent: _violet,
      action: _Toggle<_Measure>(
        value: _measure,
        options: const {_Measure.amount: 'RM', _Measure.count: 'Count'},
        onChanged: (m) => setState(() => _measure = m),
      ),
      child: SizedBox(
        height: 220,
        child: months.isEmpty
            ? const _Message(text: 'No invoices this year')
            : BarChart(
                BarChartData(
                  maxY: peak <= 0 ? 1 : peak * 1.15,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: peak <= 0 ? 1 : peak / 4,
                    getDrawingHorizontalLine: (_) => const FlLine(color: CeoLook.slate100, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        interval: peak <= 0 ? 1 : peak / 4,
                        getTitlesWidget: (v, meta) => v == meta.max
                            ? const SizedBox.shrink()
                            : Text(gmCompact(v), style: const TextStyle(fontSize: 9.5, color: CeoLook.slate400)),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(i >= 1 && i <= 12 ? _monthNames[i - 1][0] : '',
                                style: const TextStyle(fontSize: 10, color: CeoLook.slate500)),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      tooltipBgColor: CeoLook.slate800,
                      getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
                        '${_monthNames[group.x - 1]} ${rodIndex == 0 ? widget.year : widget.year - 1}\n${_show(rod.toY)}',
                        const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                    touchCallback: (event, response) {
                      final spot = response?.spot;
                      if (event is FlTapUpEvent && spot != null) widget.onOpenMonth(spot.touchedBarGroup.x);
                    },
                  ),
                  barGroups: [
                    for (final m in months)
                      BarChartGroupData(x: m.month, barsSpace: 2, barRods: [
                        BarChartRodData(
                          toY: _now(m),
                          color: _violet,
                          width: 7,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                        BarChartRodData(
                          toY: _before(m),
                          color: _violet.withValues(alpha: 0.28),
                          width: 7,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ]),
                  ],
                ),
              ),
      ),
    );
  }
}

class _TopCustomersCard extends StatefulWidget {
  const _TopCustomersCard({
    required this.monthName,
    required this.year,
    required this.thisMonth,
    required this.thisYear,
    required this.onOpen,
  });

  final String monthName;
  final int year;
  final List<GmTopCustomer> thisMonth;
  final List<GmTopCustomer> thisYear;
  final ValueChanged<GmTopCustomer> onOpen;

  @override
  State<_TopCustomersCard> createState() => _TopCustomersCardState();
}

class _TopCustomersCardState extends State<_TopCustomersCard> {
  bool _year = false;

  @override
  Widget build(BuildContext context) {
    final rows = _year ? widget.thisYear : widget.thisMonth;
    final peak = rows.fold<double>(1, (p, c) => c.amount > p ? c.amount : p);
    return _Card(
      title: 'Top customers',
      subtitle: _year ? '${widget.year}' : widget.monthName,
      accent: _teal,
      action: _Toggle<bool>(
        value: _year,
        options: const {false: 'Month', true: 'Year'},
        onChanged: (v) => setState(() => _year = v),
      ),
      child: rows.isEmpty
          ? const _Message(text: 'No invoices in this period')
          : Column(children: [
              for (var i = 0; i < rows.length; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => widget.onOpen(rows[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Column(children: [
                      Row(children: [
                        SizedBox(
                          width: 20,
                          child: Text('${i + 1}',
                              style:
                                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: CeoLook.slate400)),
                        ),
                        Expanded(
                          child: Text(rows[i].customerName.isEmpty ? 'No name' : rows[i].customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: CeoLook.slate800)),
                        ),
                        Text(gmRm(rows[i].amount),
                            style:
                                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: CeoLook.slate700)),
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        const SizedBox(width: 20),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: rows[i].amount / peak,
                              minHeight: 5,
                              color: _teal,
                              backgroundColor: CeoLook.slate100,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${_count.format(rows[i].invoices)} inv',
                            style: const TextStyle(fontSize: 10.5, color: CeoLook.slate500)),
                      ]),
                    ]),
                  ),
                ),
            ]),
    );
  }
}

/// Search by invoice number or customer (pick from the names offered), Month / Year / dates / all dates; each
/// row opens its invoice PDF.
class _SearchCard extends StatefulWidget {
  const _SearchCard({required this.state, required this.cubit});

  final GmDashboardState state;
  final GmDashboardCubit cubit;

  @override
  State<_SearchCard> createState() => _SearchCardState();
}

class _SearchCardState extends State<_SearchCard> {
  final _invoice = TextEditingController();
  Timer? _typing;
  int? _opening;

  /// Every customer with an invoice, for the customer dropdown (searched in its sheet); read once.
  List<GmCustomerMatch> _customers = const [];
  bool _customersLoading = true;

  @override
  void initState() {
    super.initState();
    _sync(widget.state.search);
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    try {
      final all = await widget.cubit.api.customers('');
      if (mounted) setState(() => _customers = all);
    } catch (_) {
      // The dropdown stays empty; the invoice search still works.
    } finally {
      if (mounted) setState(() => _customersLoading = false);
    }
  }

  @override
  void didUpdateWidget(covariant _SearchCard old) {
    super.didUpdateWidget(old);
    if (old.state.search != widget.state.search) _sync(widget.state.search);
  }

  /// A tile, bar or customer set a new search: show its invoice number in the box.
  void _sync(GmSearch s) {
    if (_invoice.text != s.invoiceNo) _invoice.text = s.invoiceNo;
  }

  @override
  void dispose() {
    _typing?.cancel();
    _invoice.dispose();
    super.dispose();
  }

  GmSearch get _s => widget.state.search;

  void _searchTyped() {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 500), () {
      final invoice = _invoice.text.trim();
      // An invoice number is looked up over every date: the server does not apply From / To then.
      final label = [
        if (invoice.isNotEmpty) 'Invoice "$invoice"',
        if (_s.customerId != null) _s.customer,
        if (invoice.isNotEmpty) 'all dates',
      ].join(' · ');
      widget.cubit.search(GmSearch(
        from: _s.from,
        to: _s.to,
        invoiceNo: invoice,
        customer: _s.customer,
        customerId: _s.customerId,
        label: label.isEmpty ? 'This month' : label,
      ));
    });
  }

  /// A customer picked in the dropdown (all their invoices, every date), or none (null) to drop the filter.
  void _pickCustomer(GmCustomerMatch? m) {
    _typing?.cancel();
    if (m != null) {
      widget.cubit.showCustomer(m.customerId, m.customerName);
      return;
    }
    final invoice = _invoice.text.trim();
    widget.cubit.search(GmSearch(
      from: _s.from,
      to: _s.to,
      invoiceNo: invoice,
      label: invoice.isEmpty ? 'This month' : 'Invoice "$invoice" · all dates',
    ));
  }

  /// An invoice number is typed (not yet sent): the dates do not apply.
  bool get _byNumber => _invoice.text.trim().isNotEmpty;

  /// The period the list shows, for the chips: null when an invoice number is searched (all dates).
  _Period? _period(DateTime month) {
    if (_byNumber) return null;
    final f = _s.from;
    final t = _s.to;
    if (f == null && t == null) return _s.customerId != null ? _Period.all : _Period.month;
    if (t == null && f != null && f.year <= 2000) return _Period.all;
    if (f == DateTime(month.year, month.month) && t == DateTime(month.year, month.month + 1, 0)) return _Period.month;
    if (f == DateTime(month.year) && t == DateTime(month.year, 12, 31)) return _Period.year;
    return _Period.custom;
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _s.from != null && _s.to != null ? DateTimeRange(start: _s.from!, end: _s.to!) : null,
    );
    if (picked == null) return;
    _withDates(picked.start, picked.end, '${_day.format(picked.start)} – ${_day.format(picked.end)}');
  }

  void _withDates(DateTime? from, DateTime? to, String label) => widget.cubit.search(GmSearch(
        from: from,
        to: to,
        invoiceNo: _s.invoiceNo,
        customer: _s.customer,
        customerId: _s.customerId,
        label: _s.customerId != null ? '${_s.customer} · $label' : label,
      ));

  void _clearAll() {
    _typing?.cancel();
    _invoice.clear();
    final now = DateTime.now();
    widget.cubit.search(GmSearch(
      from: DateTime(now.year, now.month),
      to: DateTime(now.year, now.month + 1, 0),
      label: 'This month',
    ));
  }

  Future<void> _openPdf(GmInvoiceRow row) async {
    setState(() => _opening = row.id);
    try {
      await SystemHelpers.launchInBrowser(await widget.cubit.api.printUrl(row.id));
    } on ApiFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('The invoice PDF could not be opened')));
      }
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final month = st.month;
    return _Card(
      title: 'Find invoices',
      subtitle: st.search.label.isEmpty ? 'Search' : st.search.label,
      accent: _orange,
      action: TextButton.icon(
        key: const Key('gm_search_clear'),
        onPressed: _clearAll,
        icon: const Icon(Icons.restart_alt_rounded, size: 16),
        label: const Text('Reset', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        style: TextButton.styleFrom(foregroundColor: CeoLook.slate500, visualDensity: VisualDensity.compact),
      ),
      // Rebuilt as the invoice number is typed, so the dates fade at once (before the search is sent).
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _invoice,
        builder: (context, typed, _) {
          final period = _period(month);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const _FieldLabel('Invoice number'),
            TextField(
              key: const Key('gm_invoice_no'),
              controller: _invoice,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: CeoLook.slate900),
              decoration: _box(
                'e.g. INV00044',
                Icons.receipt_long_rounded,
                suffix: typed.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear invoice number',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _invoice.clear();
                          _searchTyped();
                        },
                      ),
              ),
              onChanged: (_) => _searchTyped(),
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _byNumber
                  ? const _AllDatesNote(key: Key('gm_all_dates_note'))
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 12),
            const _FieldLabel('Customer'),
            SearchablePickerField<GmCustomerMatch>(
              key: const Key('gm_customer'),
              items: _customers,
              // The list's own row, so the sheet marks it; a customer picked from a row or a tile may not be in it.
              value: _customers.where((c) => c.customerId == st.search.customerId).firstOrNull,
              itemLabel: (c) => '${c.customerName.isEmpty ? 'Customer ${c.customerId}' : c.customerName}'
                  '  ·  ${_count.format(c.invoices)} inv',
              hint: _customersLoading ? 'Loading customers…' : 'All customers',
              sheetTitle: 'Customer',
              searchThreshold: 0,
              enabled: !_customersLoading,
              onChanged: _pickCustomer,
            ),
            const SizedBox(height: 12),
            _FieldLabel(_byNumber ? 'Dates (not used for an invoice number)' : 'Dates'),
            IgnorePointer(
              ignoring: _byNumber,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _byNumber ? 0.35 : 1,
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  _PeriodChip(
                    label: _monthTitle.format(month),
                    selected: period == _Period.month,
                    onTap: () => _withDates(DateTime(month.year, month.month), DateTime(month.year, month.month + 1, 0),
                        _monthTitle.format(month)),
                  ),
                  _PeriodChip(
                    label: '${month.year}',
                    selected: period == _Period.year,
                    onTap: () => _withDates(DateTime(month.year), DateTime(month.year, 12, 31), '${month.year}'),
                  ),
                  _PeriodChip(
                    label: 'All dates',
                    selected: period == _Period.all,
                    onTap: () => _withDates(DateTime(2000), null, 'All dates'),
                  ),
                  _PeriodChip(
                    label: period == _Period.custom && _s.from != null && _s.to != null
                        ? '${_day.format(_s.from!)} – ${_day.format(_s.to!)}'
                        : 'Pick dates',
                    icon: Icons.date_range_rounded,
                    selected: period == _Period.custom,
                    onTap: _pickDates,
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            _ResultsHeader(list: st.list, loading: st.listLoading),
            if (st.listError != null)
              _Message(text: st.listError!, error: true)
            else if (st.list.rows.isEmpty && !st.listLoading)
              const _EmptyResults()
            else
              for (final r in st.list.rows)
                _InvoiceTile(
                  row: r,
                  opening: _opening == r.id,
                  onOpenPdf: () => _openPdf(r),
                  onOpenCustomer: () {
                    _invoice.clear();
                    widget.cubit.showCustomer(r.customerId, r.customerName);
                  },
                ),
            if (st.canShowMore)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  child: OutlinedButton.icon(
                    onPressed: widget.cubit.showMore,
                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                    label: Text('Show up to ${GmDashboardCubit.maxRows} '
                        '(${_count.format(st.list.totalInvoices)} found)'),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }

  InputDecoration _box(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: CeoLook.slate400),
        isDense: true,
        prefixIcon: Icon(icon, size: 18, color: CeoLook.slate400),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: CeoLook.slate200)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: CeoLook.slate200)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _orange, width: 1.4)),
      );
}

enum _Period { month, year, all, custom }

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, left: 2),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: CeoLook.slate500)),
      );
}

/// Shown while an invoice number is typed: it is looked up over every date.
class _AllDatesNote extends StatelessWidget {
  const _AllDatesNote({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          border: Border.all(color: const Color(0xFFBFDBFE)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(children: [
          Icon(Icons.travel_explore_rounded, size: 16, color: _blue),
          SizedBox(width: 8),
          Expanded(
            child: Text('Searching all dates. The dates below are not used for an invoice number.',
                style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), fontWeight: FontWeight.w500)),
          ),
        ]),
      );
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? _orange.withValues(alpha: 0.10) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(99),
          side: BorderSide(color: selected ? _orange : CeoLook.slate200, width: selected ? 1.3 : 1),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected)
                const Padding(
                    padding: EdgeInsets.only(right: 4), child: Icon(Icons.check_rounded, size: 14, color: _orange))
              else if (icon != null)
                Padding(padding: const EdgeInsets.only(right: 4), child: Icon(icon, size: 14, color: CeoLook.slate500)),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? const Color(0xFF9A3412) : CeoLook.slate700)),
            ]),
          ),
        ),
      );
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({required this.list, required this.loading});

  final GmInvoiceList list;
  final bool loading;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: CeoLook.slate50, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_count.format(list.totalInvoices)} ${list.totalInvoices == 1 ? 'invoice' : 'invoices'}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: CeoLook.slate900)),
              if (list.totalInvoices > list.rows.length)
                Text('Showing the newest ${_count.format(list.rows.length)}',
                    style: const TextStyle(fontSize: 11, color: CeoLook.slate500)),
            ]),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: _violet.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(99)),
            child: Text(gmRm(list.totalAmount),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF5B21B6))),
          ),
        ]),
      );
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Column(children: [
          Icon(Icons.search_off_rounded, size: 36, color: CeoLook.slate300),
          SizedBox(height: 8),
          Text('No invoices found',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: CeoLook.slate600)),
          SizedBox(height: 2),
          Text('Check the invoice number, or pick another customer or dates.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: CeoLook.slate400)),
        ]),
      );
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({required this.row, required this.opening, required this.onOpenPdf, required this.onOpenCustomer});

  final GmInvoiceRow row;
  final bool opening;
  final VoidCallback onOpenPdf;
  final VoidCallback onOpenCustomer;

  @override
  Widget build(BuildContext context) {
    final cur = row.currency.toUpperCase();
    final foreign = cur.isNotEmpty && cur != 'RM' && cur != 'MYR';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: CeoLook.slate200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: _violet.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(9)),
              child: const Icon(Icons.receipt_long_rounded, size: 18, color: _violet),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row.invoiceNo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: CeoLook.slate900)),
                Text(row.invoiceDate == null ? '' : _day.format(row.invoiceDate!),
                    style: const TextStyle(fontSize: 11.5, color: CeoLook.slate500)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(gmRm(row.amount),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: CeoLook.slate900)),
              if (foreign)
                Text('${row.currency} ${_money.format(row.invoiceAmount)}',
                    style: const TextStyle(fontSize: 11, color: CeoLook.slate500)),
            ]),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: CeoLook.slate100)),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  onTap: onOpenCustomer,
                  child: Row(children: [
                    const Icon(Icons.business_rounded, size: 14, color: _teal),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(row.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: _teal, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
                if (row.jobNo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(children: [
                      const Icon(Icons.work_outline_rounded, size: 13, color: CeoLook.slate400),
                      const SizedBox(width: 5),
                      Text('Job ${row.jobNo}', style: const TextStyle(fontSize: 11.5, color: CeoLook.slate500)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: opening ? null : onOpenPdf,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFEE2E2),
                foregroundColor: const Color(0xFFB91C1C),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: opening
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf_rounded, size: 16),
              label: const Text('PDF', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ]),
        ]),
      ),
    );
  }
}

enum _CustomerTab { big, bookingLess, stopped, oneTime }

const _customerTabs = {
  _CustomerTab.big: ('Big customers', 'Most jobs in the last 12 months, with the last 3 months against their normal.'),
  _CustomerTab.bookingLess: (
    'Booking less',
    'Giving far fewer jobs than their normal (60% or less in the last 3 months).'
  ),
  _CustomerTab.stopped: ('Stopped', 'Gave 6 or more jobs in the year before, and no job for 60 days or more.'),
  _CustomerTab.oneTime: ('One job', 'Gave their first job a month or more ago and never came back.'),
};

/// Label, text colour and background of each customer status.
const _statusLook = {
  'NEW': ('New', Color(0xFF0369A1), Color(0xFFE0F2FE)),
  'GROWING': ('Growing', Color(0xFF047857), Color(0xFFD1FAE5)),
  'STEADY': ('Steady', CeoLook.slate600, CeoLook.slate100),
  'DROPPING': ('Dropping', Color(0xFFC2410C), Color(0xFFFFEDD5)),
  'BOOKING_LESS': ('Booking less', Color(0xFFBE123C), Color(0xFFFFE4E6)),
  'STOPPED': ('Stopped', Color(0xFF92400E), Color(0xFFFEF3C7)),
};

/// Which customers give jobs and which stopped: four numbers, four tabs, a card per customer; a tap lists the
/// customer's invoices in Find invoices.
class _CustomerHealthCard extends StatefulWidget {
  const _CustomerHealthCard({required this.report, required this.loading, required this.error, required this.onOpen});

  final GmCustomerReport? report;
  final bool loading;
  final String? error;
  final ValueChanged<GmCustomerRow> onOpen;

  @override
  State<_CustomerHealthCard> createState() => _CustomerHealthCardState();
}

class _CustomerHealthCardState extends State<_CustomerHealthCard> {
  _CustomerTab _tab = _CustomerTab.big;
  bool _all = false;

  List<GmCustomerRow> _rows(GmCustomerReport r) => switch (_tab) {
        _CustomerTab.big => r.big,
        _CustomerTab.bookingLess => r.bookingLess,
        _CustomerTab.stopped => r.stopped,
        _CustomerTab.oneTime => r.oneTime,
      };

  int _countOf(GmCustomerReport r, _CustomerTab t) => switch (t) {
        _CustomerTab.big => r.bigCount,
        _CustomerTab.bookingLess => r.bookingLessCount,
        _CustomerTab.stopped => r.stoppedCount,
        _CustomerTab.oneTime => r.oneTimeCount,
      };

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return _Card(
      title: 'Customers',
      subtitle: 'Who gives jobs, who stopped. Tap a customer to see their invoices.',
      accent: _teal,
      action: widget.loading && r != null
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : null,
      child: r == null
          ? (widget.error != null
              ? _Message(text: widget.error!, error: true)
              : const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator())))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LayoutBuilder(builder: (context, c) {
                const gap = 8.0;
                final perRow = c.maxWidth >= 560 ? 4 : 2;
                final w = (c.maxWidth - gap * (perRow - 1)) / perRow;
                final stats = [
                  ('Active', r.activeCustomers, 'job in last 90 days', CeoLook.slate900),
                  ('New', r.newCustomers, 'first job in 90 days', const Color(0xFF059669)),
                  ('Booking less', r.bookingLessCount, 'below their normal', const Color(0xFFE11D48)),
                  ('Stopped', r.stoppedCount, 'no job 60+ days', const Color(0xFFD97706)),
                ];
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (final (label, value, hint, color) in stats)
                    Container(
                      width: w,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: CeoLook.slate50,
                        border: Border.all(color: CeoLook.slate100),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label.toUpperCase(),
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                                color: CeoLook.slate500)),
                        Text(_count.format(value),
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
                        Text(hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10.5, color: CeoLook.slate400)),
                      ]),
                    ),
                ]);
              }),
              const SizedBox(height: 12),
              // All four tabs always in view, even: two by two on a phone, one row on a tablet.
              LayoutBuilder(builder: (context, c) {
                const gap = 6.0;
                final perRow = c.maxWidth >= 560 ? 4 : 2;
                final w = (c.maxWidth - gap * (perRow - 1)) / perRow;
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (final t in _CustomerTab.values)
                    SizedBox(
                      width: w,
                      child: _TabButton(
                        key: Key('gm_customers_${t.name}'),
                        label: _customerTabs[t]!.$1,
                        count: _countOf(r, t),
                        selected: _tab == t,
                        onTap: () => setState(() {
                          _tab = t;
                          _all = false;
                        }),
                      ),
                    ),
                ]);
              }),
              const SizedBox(height: 6),
              Text(_customerTabs[_tab]!.$2, style: const TextStyle(fontSize: 11.5, color: CeoLook.slate500)),
              const SizedBox(height: 4),
              ..._list(r),
            ]),
    );
  }

  List<Widget> _list(GmCustomerReport r) {
    final rows = _rows(r);
    if (rows.isEmpty) return const [_Message(text: 'No customers here — good news')];
    final shown = _all ? rows : rows.take(8).toList();
    return [
      for (final c in shown)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _CustomerTile(row: c, tab: _tab, onTap: () => widget.onOpen(c)),
        ),
      if (rows.length > shown.length)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _all = true),
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: Text('Show all ${_count.format(rows.length)}'),
            ),
          ),
        ),
    ];
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.row, required this.tab, required this.onTap});

  final GmCustomerRow row;
  final _CustomerTab tab;
  final VoidCallback onTap;

  String _perMonth(double v) => v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final look = _statusLook[row.status] ?? _statusLook['STEADY']!;
    final change = row.changePct;
    final (String main, String sub) = switch (tab) {
      _CustomerTab.big => (
          '${_count.format(row.jobsLast365)} jobs',
          '${_perMonth(row.normalPerMonth)}/mo normal · ${_perMonth(row.last90PerMonth)}/mo now'
        ),
      _CustomerTab.bookingLess => (
          '-${_perMonth((row.normalPerMonth - row.last90PerMonth).clamp(0, double.infinity))}/mo',
          '${_perMonth(row.normalPerMonth)}/mo normal → ${_perMonth(row.last90PerMonth)}/mo now'
              '${row.jobTypeDropped.isEmpty ? '' : ' · ${row.jobTypeDropped} dropped'}'
        ),
      _CustomerTab.stopped => (
          '${_count.format(row.daysSinceLastJob)} days quiet',
          '${_count.format(row.jobsBeforeStop)} jobs before · last ${row.lastJobDate == null ? '—' : _day.format(row.lastJobDate!)}'
        ),
      _CustomerTab.oneTime => (
          row.lastJobDate == null ? '—' : _day.format(row.lastJobDate!),
          '${_count.format(row.daysSinceLastJob)} days ago'
        ),
    };
    final mainColor = switch (tab) {
      _CustomerTab.bookingLess => const Color(0xFFE11D48),
      _CustomerTab.stopped => const Color(0xFFB45309),
      _ => CeoLook.slate900,
    };
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: CeoLook.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(row.name.isEmpty ? 'Customer ${row.customerId}' : row.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: CeoLook.slate900)),
              ),
              const SizedBox(width: 8),
              Text(main, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: mainColor)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: look.$3, borderRadius: BorderRadius.circular(99)),
                child: Text(look.$1, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: look.$2)),
              ),
              if (tab == _CustomerTab.big && change != null) ...[
                const SizedBox(width: 6),
                _ChangeText(pct: change),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: CeoLook.slate500)),
              ),
            ]),
            if (row.handledByName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('Handled by ${row.handledByName}',
                    style: const TextStyle(fontSize: 10.5, color: CeoLook.slate400)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// `↑ 11%` / `↓ 6%` / `– 0%` with an arrow icon (the ▲ ▼ symbols are missing from some phone fonts). Green at
/// [colourFrom] % and above, red at minus [colourFrom] % and below, grey between.
class _ChangeText extends StatelessWidget {
  const _ChangeText({required this.pct, this.suffix = '', this.decimals = 0, this.colourFrom = 10});

  final double pct;
  final String suffix;
  final int decimals;
  final double colourFrom;

  @override
  Widget build(BuildContext context) {
    final up = pct > 0 && pct >= colourFrom;
    final down = pct < 0 && pct <= -colourFrom;
    final color = up
        ? const Color(0xFF059669)
        : down
            ? const Color(0xFFE11D48)
            : CeoLook.slate500;
    final icon = pct > 0
        ? Icons.arrow_upward_rounded
        : pct < 0
            ? Icons.arrow_downward_rounded
            : Icons.remove_rounded;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 12, color: color),
      const SizedBox(width: 2),
      Flexible(
        child: Text('${pct.abs().toStringAsFixed(decimals)}%$suffix',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      ),
    ]);
  }
}

/// One customers tab: its name and how many customers are in it; the open one is dark.
class _TabButton extends StatelessWidget {
  const _TabButton({super.key, required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? CeoLook.slate900 : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? CeoLook.slate900 : CeoLook.slate200),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : CeoLook.slate700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white.withValues(alpha: 0.18) : CeoLook.slate100,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(_count.format(count),
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700, color: selected ? Colors.white : CeoLook.slate600)),
              ),
            ]),
          ),
        ),
      );
}
