import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/widgets/ui/formats.dart';

import '../data/ceo_analytics_models.dart';
import 'ceo_look.dart';
import 'ceo_widgets.dart';

/// The CEO dashboard's charts in the web look (change `ceo-dashboard-web-look`, charts 2026-11-06): slate axis
/// labels, a dark tooltip, rounded bars, soft gradient areas. Every chart shows its value on a tap.

/// Web chart colours (`ceoDashboard.constants.ts` CATEGORY_COLORS, OTHER_COLOR, the ageing ramps).
abstract final class CeoChartColors {
  static const series = [
    Color(0xFF2A78D6),
    Color(0xFFEB6834),
    Color(0xFF1BAF7A),
    Color(0xFFEDA100),
    Color(0xFFE87BA4),
    Color(0xFF008300),
    Color(0xFF6250D6),
  ];
  static const other = Color(0xFF94A3B8);

  /// Receivable light to dark blue, payable light to dark orange: older debt is darker.
  static const receivableRamp = [
    Color(0xFFBFDBFE),
    Color(0xFF93C5FD),
    Color(0xFF3B82F6),
    Color(0xFF1D4ED8),
    Color(0xFF1E3A8A),
  ];
  static const payableRamp = [
    Color(0xFFFED7AA),
    Color(0xFFFDBA74),
    Color(0xFFF97316),
    Color(0xFFC2410C),
    Color(0xFF7C2D12),
  ];
  static const receivable = Color(0xFF3B82F6);
  static const payable = Color(0xFFF97316);
}

TextStyle _axis({bool strong = false, Color? color}) => AppTypography.badgeText(
    color: color ?? (strong ? CeoLook.slate700 : CeoLook.slate400),
    fontWeight: strong ? FontWeight.w800 : FontWeight.w500);

TextStyle get _tipTitle => AppTypography.badgeText(color: Colors.white, fontWeight: FontWeight.w800);
TextStyle get _tipBody =>
    AppTypography.badgeText(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w500);

/// `Oct`, from `October 2026` / `Oct 2026`.
String ceoMonthShort(String name) {
  final w = name.trim().split(RegExp(r'\s+')).first;
  return w.length <= 3 ? w : w.substring(0, 3);
}

/// A small trend line with a soft gradient under it (the top card's 12 months, the days of Money Received).
/// The last point is marked; a tap shows the point's label and amount.
class CeoTrendChart extends StatelessWidget {
  const CeoTrendChart({
    super.key,
    required this.labels,
    required this.amounts,
    required this.color,
    this.height = 92,
    this.axisLabels,
    this.tipLabels,
  });

  /// Oldest first.
  final List<String> labels;
  final List<double> amounts;
  final Color color;
  final double height;

  /// Under the chart: only these indexes get their label (null: first, middle and last).
  final Set<int>? axisLabels;

  /// The tooltip's title per point (default [labels]).
  final List<String>? tipLabels;

  @override
  Widget build(BuildContext context) {
    if (amounts.isEmpty) return SizedBox(height: height);
    final best = amounts.fold<double>(0, (a, v) => v > a ? v : a);
    final top = best <= 0 ? 1.0 : best * 1.18;
    final n = amounts.length;
    final shown = axisLabels ?? {0, n ~/ 2, n - 1};
    // a little room at both ends so the first and last labels are not cut
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: (n - 1).toDouble().clamp(1, double.infinity),
            minY: 0,
            maxY: top,
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 18,
                  interval: 1,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i != v || i < 0 || i >= n || !shown.contains(i)) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(labels[i], style: _axis(strong: i == n - 1)),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                tooltipBgColor: CeoLook.slate900,
                tooltipRoundedRadius: 8,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem('${(tipLabels ?? labels)[s.x.round()]}\n', _tipTitle,
                        children: [TextSpan(text: Fmt.rm(s.y), style: _tipBody)]),
                ],
              ),
              getTouchedSpotIndicator: (bar, idx) => [
                for (final _ in idx)
                  TouchedSpotIndicatorData(
                    FlLine(color: color.withValues(alpha: 0.35), strokeWidth: 1, dashArray: [3, 3]),
                    FlDotData(
                      getDotPainter: (_, __, ___, ____) =>
                          FlDotCirclePainter(radius: 4, color: Colors.white, strokeWidth: 2.5, strokeColor: color),
                    ),
                  ),
              ],
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [for (var i = 0; i < n; i++) FlSpot(i.toDouble(), amounts[i])],
                isCurved: true,
                preventCurveOverShooting: true,
                curveSmoothness: 0.28,
                color: color,
                barWidth: 2.5,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  checkToShowDot: (spot, _) => spot.x.round() == n - 1,
                  getDotPainter: (_, __, ___, ____) =>
                      FlDotCirclePainter(radius: 3.5, color: Colors.white, strokeWidth: 2.5, strokeColor: color),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The web 12-month bar colour (`ACCENT.invoice`, `YearSide.tsx`).
const ceoYearBarColor = Color(0xFF1BAF7A);

/// The 12 months as the web `YearSide.tsx` chart: "LAST 12 MONTHS" over it, one green bar per month (oldest on
/// the left, rounded tops, no grid), the month under each bar, "Peak RM …" under the chart. Sized to the screen
/// (owner 2026-11-06, tablet): the bars take about half of each month's width and the chart is taller on a tablet;
/// each bar carries its amount on top; the running month is lighter and marked "so far" (it is not a whole month).
/// A tap picks a month: its name, amount and count show in the line above the chart, and [onMonth] opens it.
/// [compact] is the one inside the top card (no box, lower).
class CeoMonthBars extends StatefulWidget {
  const CeoMonthBars({
    super.key,
    required this.names,
    required this.amounts,
    required this.counts,
    this.color = ceoYearBarColor,
    this.noun = 'jobs',
    this.onMonth,
    this.compact = false,
    this.lastIsRunning = true,
  });

  /// Oldest first (`Oct 2026` / `October 2026`).
  final List<String> names;
  final List<double> amounts;
  final List<int> counts;
  final Color color;
  final String noun;
  final ValueChanged<int>? onMonth;
  final bool compact;

  /// The newest month is the running one (the 12 months end today).
  final bool lastIsRunning;

  @override
  State<CeoMonthBars> createState() => _CeoMonthBarsState();
}

class _CeoMonthBarsState extends State<CeoMonthBars> {
  int _hot = -1;

  TextStyle _small({Color color = CeoLook.slate400, FontWeight weight = FontWeight.w500, double size = 10}) =>
      AppTypography.badgeText(color: color, fontWeight: weight).copyWith(fontSize: size);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final n = w.amounts.length;
    final best = w.amounts.fold<double>(0, (a, v) => v > a ? v : a);
    // room above the tallest bar for its amount
    final top = best <= 0 ? 1.0 : best * 1.22;
    final running = w.lastIsRunning && n > 0 ? n - 1 : -1;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 520;
      final slot = n == 0 ? box.maxWidth : box.maxWidth / n;
      final barWidth = (slot * 0.5).clamp(10.0, 46.0);
      final labelSize = wide ? 12.0 : 10.0;
      final valueSize = wide ? 11.0 : (slot < 30 ? 8.0 : 9.0);
      final height = w.compact ? (wide ? 190.0 : 140.0) : (wide ? 280.0 : 220.0);

      final chart = SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            maxY: top,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: wide ? 26 : 22,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= n) return const SizedBox.shrink();
                    final on = i == _hot;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(ceoMonthShort(w.names[i]),
                          style: _small(
                              size: labelSize,
                              color: on ? CeoLook.slate900 : (i == running ? CeoLook.slate400 : CeoLook.slate500),
                              weight: on ? FontWeight.w900 : FontWeight.w600)),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              // the amounts sit on the bars and the picked month shows above the chart, so no pop-up box
              handleBuiltInTouches: false,
              touchCallback: (event, response) {
                final i = response?.spot?.touchedBarGroupIndex ?? -1;
                if (event is FlTapUpEvent && i >= 0 && i < n) {
                  setState(() => _hot = i);
                  if (w.onMonth != null) w.onMonth!(i);
                }
              },
              touchTooltipData: BarTouchTooltipData(
                tooltipBgColor: Colors.transparent,
                tooltipPadding: EdgeInsets.zero,
                tooltipMargin: 3,
                getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                  ceoCompact(rod.toY),
                  _small(
                    size: valueSize,
                    color: group.x == _hot ? CeoLook.slate900 : CeoLook.slate600,
                    weight: group.x == _hot ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < n; i++)
                BarChartGroupData(
                  x: i,
                  // every bar shows its amount on top
                  showingTooltipIndicators: w.amounts[i] > 0 ? const [0] : const [],
                  barRods: [
                    BarChartRodData(
                      toY: w.amounts[i],
                      width: barWidth,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(barWidth >= 24 ? 6 : 4)),
                      color: i == running ? w.color.withValues(alpha: 0.4) : w.color,
                      borderSide: i == _hot ? const BorderSide(color: CeoLook.slate900, width: 1.5) : BorderSide.none,
                      // a light column behind the picked month (recharts' hover cursor)
                      backDrawRodData: BackgroundBarChartRodData(show: i == _hot, toY: top, color: CeoLook.slate50),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );

      // the picked month (or the hint) in one line above the chart
      final picked = _hot >= 0 && _hot < n ? _hot : -1;
      final header = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          Icon(Icons.bar_chart_rounded, size: wide ? 14 : 12, color: CeoLook.slate400),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              w.onMonth == null || w.compact ? 'LAST 12 MONTHS' : 'LAST 12 MONTHS · TAP A MONTH FOR ITS CUSTOMERS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _small(size: wide ? 11 : 10, weight: FontWeight.w900).copyWith(letterSpacing: 0.6),
            ),
          ),
          if (picked >= 0)
            Flexible(
              child: Text(
                '${w.names[picked]}${picked == running ? ' (so far)' : ''} · ${Fmt.rm(w.amounts[picked])} · '
                '${ceoCount(w.counts[picked])} ${w.noun}',
                key: const Key('ceo_month_bars_picked'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: _small(size: wide ? 12 : 10, color: CeoLook.slate900, weight: FontWeight.w800),
              ),
            ),
        ]),
      );
      final footer = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          Expanded(
            child: Text(
              'Peak RM ${ceoCompact(best)}${running >= 0 ? ' · ${ceoMonthShort(w.names[running])} so far (lighter)' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _small(size: wide ? 11 : 10),
            ),
          ),
          Icon(Icons.people_alt_outlined, size: wide ? 14 : 12, color: CeoLook.slate400),
        ]),
      );
      final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        header,
        SizedBox(height: wide ? 10 : 8),
        chart,
        const SizedBox(height: 4),
        footer,
      ]);
      if (w.compact) return body;
      return Container(
        padding: EdgeInsets.all(wide ? 12 : 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: CeoLook.slate100)),
        child: body,
      );
    });
  }
}

/// One slice of a [CeoDonut].
class CeoSlice {
  const CeoSlice({required this.label, required this.amount, required this.color, this.sub});

  final String label;
  final double amount;
  final Color color;

  /// A line under the label in the legend (`12 POs`).
  final String? sub;
}

/// The web donut (`ExpenseDonut.tsx`): a ring with white gaps, the total in the hole, and a legend with each
/// slice's share and amount. A tap on a slice or its legend line calls [onTap] with the slice index.
class CeoDonut extends StatefulWidget {
  const CeoDonut({
    super.key,
    required this.slices,
    required this.total,
    this.centerLabel = 'Total',
    this.onTap,
    this.legend = true,
  });

  final List<CeoSlice> slices;
  final double total;
  final String centerLabel;
  final ValueChanged<int>? onTap;
  final bool legend;

  /// The first [keep] groups and the rest folded into "Others" (grey), as the web donut.
  static List<CeoSlice> fold(List<CeoGroup> groups, {int keep = 6, String noun = ''}) {
    final shown = groups.where((g) => g.amount > 0).take(keep).toList();
    final rest = groups.where((g) => g.amount > 0).skip(keep).toList();
    final others = rest.fold<double>(0, (a, g) => a + g.amount);
    return [
      for (var i = 0; i < shown.length; i++)
        CeoSlice(
          label: shown[i].name,
          amount: shown[i].amount,
          color: CeoChartColors.series[i % CeoChartColors.series.length],
          sub: noun.isEmpty ? null : '${ceoCount(shown[i].count)} $noun',
        ),
      if (others > 0) CeoSlice(label: 'Others (${rest.length})', amount: others, color: CeoChartColors.other),
    ];
  }

  @override
  State<CeoDonut> createState() => _CeoDonutState();
}

class _CeoDonutState extends State<CeoDonut> {
  int _hot = -1;

  @override
  Widget build(BuildContext context) {
    final slices = [
      for (final s in widget.slices)
        if (s.amount > 0) s
    ];
    final sum = slices.fold<double>(0, (a, s) => a + s.amount);
    final hot = _hot >= 0 && _hot < slices.length ? slices[_hot] : null;
    final ring = SizedBox(
      width: 150,
      height: 150,
      child: Stack(alignment: Alignment.center, children: [
        if (sum > 0)
          PieChart(
            PieChartData(
              sectionsSpace: slices.length > 1 ? 2 : 0,
              centerSpaceRadius: 50,
              startDegreeOffset: -90,
              pieTouchData: PieTouchData(touchCallback: (event, response) {
                final i = response?.touchedSection?.touchedSectionIndex ?? -1;
                if (event is FlTapUpEvent) {
                  setState(() => _hot = i);
                  if (i >= 0 && widget.onTap != null) widget.onTap!(widget.slices.indexOf(slices[i]));
                }
              }),
              sections: [
                for (var i = 0; i < slices.length; i++)
                  PieChartSectionData(
                    value: slices[i].amount,
                    color: slices[i].color,
                    radius: i == _hot ? 25 : 21,
                    showTitle: false,
                  ),
              ],
            ),
          )
        else
          Container(
            width: 142,
            height: 142,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: CeoLook.slate100, width: 21)),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(hot?.label ?? widget.centerLabel,
                maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: _axis()),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('RM ${ceoCompact(hot?.amount ?? widget.total)}',
                  style: AppTypography.heading3(color: CeoLook.slate900, fontWeight: FontWeight.w900)),
            ),
            if (hot != null) Text(ceoShare(hot.amount, sum), style: _axis(strong: true)),
          ]),
        ),
      ]),
    );
    if (!widget.legend) return Center(child: ring);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: ring),
      const SizedBox(height: 10),
      for (var i = 0; i < slices.length; i++)
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            setState(() => _hot = i);
            if (widget.onTap != null) widget.onTap!(widget.slices.indexOf(slices[i]));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: slices[i].color, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(slices[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall(
                        color: i == _hot ? CeoLook.slate900 : CeoLook.slate600,
                        fontWeight: i == _hot ? FontWeight.w800 : FontWeight.w600)),
              ),
              SizedBox(
                width: 46,
                child: Text(ceoShare(slices[i].amount, sum), textAlign: TextAlign.right, style: _axis()),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 84),
                child: Text(Fmt.rm(slices[i].amount),
                    textAlign: TextAlign.right,
                    style: AppTypography.bodySmall(color: CeoLook.slate900, fontWeight: FontWeight.w800)),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Receivable and payable side by side for each age (Current, 1–30, 31–60, 61–90, 90+): blue for what customers
/// owe us, orange for what we owe. A tap shows both amounts of that age.
class CeoAgeingChart extends StatelessWidget {
  const CeoAgeingChart({super.key, required this.receivable, required this.payable});

  final List<CeoBucket> receivable;
  final List<CeoBucket> payable;

  @override
  Widget build(BuildContext context) {
    final labels = [for (final b in receivable) b.label];
    double amountOf(List<CeoBucket> l, int i) => i < l.length ? l[i].amount : 0;
    final best = [
      for (var i = 0; i < labels.length; i++) ...[amountOf(receivable, i), amountOf(payable, i)]
    ].fold<double>(0, (a, v) => v > a ? v : a);
    final top = best <= 0 ? 1.0 : best * 1.15;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 170,
        child: BarChart(
          BarChartData(
            maxY: top,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: top / 4,
              getDrawingHorizontalLine: (_) => const FlLine(color: CeoLook.slate100, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 34,
                  interval: top / 4,
                  getTitlesWidget: (v, meta) =>
                      v == 0 || v >= top ? const SizedBox.shrink() : Text(ceoCompact(v), style: _axis()),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 20,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: 5), child: Text(labels[i], style: _axis()));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                tooltipBgColor: CeoLook.slate900,
                tooltipRoundedRadius: 8,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
                  '${labels[group.x]} · ${rodIndex == 0 ? 'owed to us' : 'we owe'}\n',
                  _tipTitle,
                  children: [TextSpan(text: Fmt.rm(rod.toY), style: _tipBody)],
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < labels.length; i++)
                BarChartGroupData(x: i, barsSpace: 3, barRods: [
                  BarChartRodData(
                    toY: amountOf(receivable, i),
                    width: 11,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    color: CeoChartColors.receivable,
                  ),
                  BarChartRodData(
                    toY: amountOf(payable, i),
                    width: 11,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    color: CeoChartColors.payable,
                  ),
                ]),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Key(color: CeoChartColors.receivable, text: 'Receivable (owed to us)'),
        SizedBox(width: 14),
        _Key(color: CeoChartColors.payable, text: 'Payable (we owe)'),
      ]),
    ]);
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(text, style: AppTypography.badgeText(color: CeoLook.slate600, fontWeight: FontWeight.w600)),
      ]);
}

/// This period against the one before as two bars with the change between them (Money Received).
class CeoVersusBars extends StatelessWidget {
  const CeoVersusBars({
    super.key,
    required this.nowLabel,
    required this.now,
    required this.beforeLabel,
    required this.before,
    required this.color,
  });

  final String nowLabel;
  final double now;
  final String beforeLabel;
  final double before;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = [now, before].fold<double>(0, (a, v) => v > a ? v : a);
    Widget bar(String label, double v, Color c, bool strong) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(
              width: 70,
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.badgeText(
                      color: strong ? CeoLook.slate700 : CeoLook.slate500, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    height: 14,
                    width: top <= 0 ? 0 : (box.maxWidth * v / top).clamp(2, box.maxWidth),
                    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('RM ${ceoCompact(v)}',
                style: AppTypography.badgeText(
                    color: CeoLook.slate900, fontWeight: strong ? FontWeight.w900 : FontWeight.w600)),
          ]),
        );
    return Column(children: [
      bar(nowLabel, now, color, true),
      bar(beforeLabel, before, CeoLook.slate300, false),
    ]);
  }
}

/// `16 Oct`, for a day axis.
String ceoDayShort(String ymd) {
  final d = DateTime.tryParse(ymd);
  return d == null ? ymd : DateFormat('d MMM').format(d);
}

/// The expense categories as the web donut (kept for the Expenses card); the slice index is the category's.
class ExpenseDonut extends StatelessWidget {
  const ExpenseDonut({super.key, required this.categories, required this.total, required this.onTap});

  final List<CeoGroup> categories;
  final double total;
  final ValueChanged<int> onTap;

  static int get slices => CeoChartColors.series.length - 1;

  static Color colorOf(int index) => index < slices ? CeoChartColors.series[index] : CeoChartColors.other;

  @override
  Widget build(BuildContext context) {
    final shown = categories.take(slices).toList();
    final others = categories.skip(slices).fold<double>(0, (a, c) => a + c.amount);
    return CeoDonut(
      legend: false,
      total: total,
      slices: [
        for (var i = 0; i < shown.length; i++)
          CeoSlice(label: shown[i].name, amount: shown[i].amount, color: colorOf(i)),
        if (others > 0) CeoSlice(label: 'Others', amount: others, color: CeoChartColors.other),
      ],
      onTap: (i) {
        if (i < shown.length) onTap(i);
      },
    );
  }
}
