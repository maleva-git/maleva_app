import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

import 'daily_report_api.dart';
import 'daily_report_logic.dart';
import 'daily_report_models.dart';
import 'daily_report_trend_page.dart';
import 'daily_report_view_page.dart';
import 'widgets/daily_report_parts.dart';
import 'widgets/history_list.dart';
import 'widgets/my_report_editor.dart';

/// My Daily Report (rp1, same as the web page): the CS member's EOD report for the report day (yesterday until
/// 06:00 Malaysia time), filled by Maleva, due 20:00; and the member's past reports, read-only.
class MyDailyReportPage extends StatefulWidget {
  const MyDailyReportPage({super.key, this.api, this.today, this.pickPhoto = pickDailyReportPhoto});

  /// For tests; the app uses the registered [DailyReportApi] and the report day.
  final DailyReportApi? api;
  final String? today;
  final DrPhotoPicker pickPhoto;

  @override
  State<MyDailyReportPage> createState() => _MyDailyReportPageState();
}

class _MyDailyReportPageState extends State<MyDailyReportPage> {
  late final DailyReportApi _api = widget.api ?? sl<DailyReportApi>();
  late final String _today = widget.today ?? reportDay();
  DailyReport? _report;
  String? _error;
  bool _loading = true;
  int _loads = 0;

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
      final r = await _api.me(_today);
      if (mounted) {
        setState(() {
          _report = r;
          _loads++;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'My daily report load');
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(DrHistoryRow row) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DailyReportViewPage(id: row.id, api: _api)));

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: CustomGradientAppBar(
            title: 'My Daily Report',
            isTablet: MediaQuery.sizeOf(context).width >= 600,
            showBackButton: true,
          ),
          body: Column(children: [
            const TabBar(tabs: [Tab(text: 'Today'), Tab(text: 'History')]),
            Expanded(
              child: TabBarView(children: [
                RefreshIndicator(onRefresh: _load, child: _todayView()),
                ListView(padding: const EdgeInsets.all(12), children: [
                  DrHistoryList(api: _api, today: _today, onOpen: _open),
                ]),
              ]),
            ),
          ]),
        ),
      );

  Widget _todayView() {
    final r = _report;
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
      if (_loading && r == null) const LinearProgressIndicator(minHeight: 2),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          key: const Key('dr-my-trend'),
          onPressed: () => Navigator.push(
              context, MaterialPageRoute<void>(builder: (_) => DailyReportTrendPage(api: _api, today: widget.today))),
          icon: const Icon(Icons.trending_up, size: 18),
          label: const Text('My trend'),
        ),
      ),
      if (_error != null) DrNotice(_error!),
      if (r != null && !r.sqlReady) const DrNotice('Daily report needs the rp1-01 SQL first.'),
      if (r != null && r.sqlReady)
        DrMyReportEditor(key: ValueKey('${r.reportDate}-$_loads'), api: _api, report: r, pickPhoto: widget.pickPhoto),
    ]);
  }
}
