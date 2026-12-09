import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_job_search.dart';
import 'warehouse_missing_list.dart';
import 'warehouse_stock_parts.dart';

/// Called with a job number to open Warehouse Stock already searched for it.
typedef WarehouseOpenJob = void Function(String jobNo);

/// The warehouse home dashboard (owner 2026-11-17), the same as the web: five numbers, then ships coming, missing
/// stock in, oldest in store and today. A port team sees only its own port. Orange only for "needs you", always with
/// words, never colour alone.
class WarehouseBoardView extends StatefulWidget {
  const WarehouseBoardView({super.key, required this.api, required this.onOpenJob, this.port = ''});

  final WarehouseStockApi api;

  /// One port ("WESTPORT", the admin's Warehouse tab); empty = the person's own ports.
  final String port;
  final WarehouseOpenJob onOpenJob;

  @override
  State<WarehouseBoardView> createState() => WarehouseBoardViewState();
}

class WarehouseBoardViewState extends State<WarehouseBoardView> {
  WarehouseBoard? _board;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(WarehouseBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.port != widget.port) reload();
  }

  /// Reads the dashboard again (pull to refresh, back from Stock In).
  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final board = widget.port.isEmpty ? await widget.api.dashboard() : await widget.api.dashboard(port: widget.port);
      if (mounted) setState(() => _board = board);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse dashboard');
      if (mounted) setState(() => _error = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    if (b == null) {
      if (_error != null) return WarehouseErrorBox(_error!, onRetry: reload);
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    final mc = context.mc;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.place_outlined, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        // many ports make a long line: it wraps instead of running off the screen (owner 2026-11-26)
        Flexible(
          child: Text(warehousePortsLabel(b.ports),
              key: const Key('wb-ports'), softWrap: true, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (_loading) ...[
          const SizedBox(width: 8),
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ]),
      const SizedBox(height: 10),
      // job number search: opens Warehouse Stock searched for the job, every WR (owner 2026-11-26)
      WarehouseJobSearch(onSearch: widget.onOpenJob),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 5 : (c.maxWidth >= 600 ? 3 : 2);
        final w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _Tile(
              width: w,
              label: 'In store now',
              value: b.inStoreItems,
              sub: '${b.inStorePieces} pieces',
              icon: Icons.inventory_2_outlined),
          _Tile(width: w, label: 'Came in today', value: b.cameInToday, sub: 'stock ins', icon: Icons.south_outlined),
          _Tile(
              width: w,
              label: 'Went out today',
              value: b.wentOutToday,
              sub: '${b.wentOutPiecesToday} pieces',
              icon: Icons.north_outlined),
          _Tile(
              width: w,
              label: 'Waiting long',
              value: b.waitingLong,
              sub: 'over 30 days',
              icon: Icons.hourglass_bottom,
              alert: true),
          _Tile(
              width: w,
              label: 'Missing stock in',
              value: b.missingStockIn,
              sub: 'AT WAREHOUSE, no WR',
              icon: Icons.report_problem_outlined,
              alert: true),
        ]);
      }),
      const SizedBox(height: 12),
      _Section(
        title: 'Ships coming (next 3 days)',
        icon: Icons.directions_boat_outlined,
        count: b.shipsComing.length,
        empty: 'No ship is coming for cargo in store in the next 3 days.',
        children: [
          for (final i in b.shipsComing)
            _ItemRow(
              item: i,
              onTap: () => widget.onOpenJob(i.jobNo),
              rightTop: [warehouseShipDayText(i.shipDate, b.today), if (i.shipTime.isNotEmpty) 'ETB ${i.shipTime}']
                  .join(' '),
              rightBottom: '${i.forShip}\n${i.piecesLeft} of ${i.piecesTotal} left',
            ),
        ],
      ),
      _Section(
        title: 'Missing stock in',
        icon: Icons.report_problem_outlined,
        count: b.missingStockIn,
        empty: 'Every job AT WAREHOUSE has its stock in. Well done.',
        children: [
          // every job, a vessel search and Newest / Oldest first (owner 2026-11-26)
          if (b.missing.isNotEmpty) WarehouseMissingList(rows: b.missing, onStockIn: widget.onOpenJob),
        ],
      ),
      _Section(
        title: 'Cargo in store (longest waiting)',
        icon: Icons.inventory_2_outlined,
        count: b.inStoreItems,
        empty: 'Nothing is in store.',
        children: [
          for (final i in (b.stored.isNotEmpty ? b.stored : b.oldest).take(15))
            _ItemRow(
              item: i,
              onTap: () => widget.onOpenJob(i.jobNo),
              rightTop: '${i.days} ${i.days == 1 ? 'day' : 'days'}',
              rightBottom: '${i.piecesLeft} of ${i.piecesTotal} left',
              rightWarn: i.days > 30,
            ),
        ],
      ),
      _Section(
        title: 'Today',
        icon: Icons.schedule,
        count: b.activity.length,
        empty: 'No stock in or stock out yet today.',
        children: [
          for (final a in b.activity)
            ListTile(
              key: ValueKey('wb-activity-${a.kind}-${a.runningNo}-${a.time}'),
              leading: Icon(a.kind == 'IN' ? Icons.south_outlined : Icons.north_outlined,
                  color: a.kind == 'IN' ? Colors.green.shade700 : Theme.of(context).colorScheme.primary),
              title: Text('${a.kind == 'IN' ? 'In' : 'Out'} · ${a.runningNo}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${a.jobNo} · ${a.kind == 'OUT' ? '${a.pieces} pcs · ' : ''}${a.text}'),
              trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(a.time, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(a.byName, style: TextStyle(color: mc.muted, fontSize: 12)),
                  ]),
            ),
        ],
      ),
      if (b.week.isNotEmpty) _WeekCard(week: b.week),
      _AgeCard(fresh: b.agesFresh, middle: b.agesMiddle, old: b.agesOld),
    ]);
  }
}

class _Tile extends StatelessWidget {
  const _Tile(
      {required this.width,
      required this.label,
      required this.value,
      required this.sub,
      required this.icon,
      this.alert = false});

  final double width;
  final String label;
  final int value;
  final String sub;
  final IconData icon;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final warn = alert && value > 0;
    final orange = Colors.orange.shade800;
    return Container(
      key: ValueKey('wb-tile-$label'),
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: warn ? Colors.orange.shade300 : mc.outline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: (warn ? orange : Theme.of(context).colorScheme.primary).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: warn ? orange : Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
              child: Text(label.toUpperCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: mc.muted))),
        ]),
        const SizedBox(height: 8),
        Text('$value', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: warn ? orange : null)),
        Text(warn ? 'Needs you · $sub' : sub,
            style: TextStyle(fontSize: 12, color: warn ? orange : mc.muted, fontWeight: warn ? FontWeight.w600 : null)),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
      {required this.title, required this.icon, required this.count, required this.empty, required this.children});

  final String title;
  final IconData icon;
  final int count;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: mc.surface2, borderRadius: BorderRadius.circular(12)),
              child: Text('$count', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          ]),
        ),
        const Divider(height: 1),
        if (count == 0)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(empty, textAlign: TextAlign.center, style: TextStyle(color: mc.muted)),
          )
        else
          ...children,
      ]),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(
      {required this.item,
      required this.onTap,
      required this.rightTop,
      required this.rightBottom,
      this.rightWarn = false});

  final WarehouseBoardItem item;
  final VoidCallback onTap;
  final String rightTop;
  final String rightBottom;
  final bool rightWarn;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return ListTile(
      key: ValueKey('wb-item-${item.id}'),
      onTap: onTap,
      title: Text(item.runningNo, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text('${item.jobNo} · ${item.customerName}\n${item.whereStored}',
          maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing:
          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(rightTop, style: TextStyle(fontWeight: FontWeight.w800, color: rightWarn ? Colors.orange.shade800 : null)),
        Text(rightBottom, style: TextStyle(color: mc.muted, fontSize: 12)),
      ]),
    );
  }
}

const _inColour = Color(0xFF2563EB);
const _outColour = Color(0xFF0D9488);

/// Stock ins and stock outs, last 7 days, as simple paired bars (owner 2026-11-17, like the web).
class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.week});

  final List<WarehouseBoardDay> week;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final ins = week.fold<int>(0, (t, d) => t + d.ins);
    final outs = week.fold<int>(0, (t, d) => t + d.outs);
    final top = week.fold<int>(1, (t, d) => [t, d.ins, d.outs].reduce((a, b) => a > b ? a : b));
    Widget bar(int n, Color c) => Container(
          width: 10,
          height: n == 0 ? 2 : 4 + 96 * n / top,
          decoration: BoxDecoration(
              color: n == 0 ? mc.outline : c, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
        );
    Widget legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(t, style: TextStyle(fontSize: 12, color: mc.muted)),
        ]);
    return Card(
      key: const Key('wb-week'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Stock movement', style: TextStyle(fontWeight: FontWeight.w800)),
          Text('Last 7 days · $ins stock in · $outs stock out', style: TextStyle(fontSize: 12, color: mc.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 14, children: [legend(_inColour, 'Stock in'), legend(_outColour, 'Stock out')]),
          const SizedBox(height: 12),
          SizedBox(
            height: 124,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final d in week)
                Expanded(
                  child: Semantics(
                    label: '${warehouseWeekday(d.day)}: ${d.ins} in, ${d.outs} out',
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        bar(d.ins, _inColour),
                        const SizedBox(width: 3),
                        bar(d.outs, _outColour),
                      ]),
                      const SizedBox(height: 6),
                      Text(warehouseWeekday(d.day), style: TextStyle(fontSize: 11, color: mc.muted)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Cargo in store by age: three tinted boxes (green / amber / red, always with words).
class _AgeCard extends StatelessWidget {
  const _AgeCard({required this.fresh, required this.middle, required this.old});

  final int fresh;
  final int middle;
  final int old;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final total = fresh + middle + old;
    Widget box(int n, String label, Color bg, Color fg) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
              Text('${warehousePercent(n, total)}%', style: TextStyle(fontSize: 11, color: fg)),
            ]),
          ),
        );
    return Card(
      key: const Key('wb-ages'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Cargo age', style: TextStyle(fontWeight: FontWeight.w800)),
          Text('$total ${total == 1 ? 'entry' : 'entries'} in store', style: TextStyle(fontSize: 12, color: mc.muted)),
          const SizedBox(height: 10),
          Row(children: [
            box(fresh, '0–7 days', Colors.green.shade50, Colors.green.shade800),
            const SizedBox(width: 8),
            box(middle, '8–30 days', Colors.amber.shade50, Colors.brown.shade700),
            const SizedBox(width: 8),
            box(old, 'Over 30 days', Colors.red.shade50, Colors.red.shade800),
          ]),
        ]),
      ),
    );
  }
}
