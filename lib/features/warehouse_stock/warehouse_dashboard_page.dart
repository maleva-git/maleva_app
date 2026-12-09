import 'package:flutter/material.dart';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/auth/presentation/mode_switch_button.dart';
import 'package:maleva/features/notifications/notification_bell.dart';

import 'package:maleva/core/di/injection.dart';

import 'warehouse_board.dart';
import 'warehouse_stock_page.dart';

/// The home of a warehouse sign-in (role 700, owner 2026-11-17; change ws1-warehouse-stock-in).
const String warehouseDashboardPath = '/dashboard/warehouse';

/// Warehouse dashboard: a greeting, a job number search (owner 2026-11-17, same as the web home: opens Stored searched
/// for the job, All filter) and two big buttons into Warehouse Stock In (Stock in, Stored). The app bar has what every
/// office dashboard has (bell, Driver mode for a linked driver, sign out). No side menu: the warehouse team works only
/// from this page (owner 2026-11-20, same as the web).
class WarehouseDashboardPage extends StatefulWidget {
  const WarehouseDashboardPage({super.key, this.api});

  /// For tests; the page uses the registered [WarehouseStockApi].
  final WarehouseStockApi? api;

  static String greeting(DateTime now) => now.hour < 12
      ? 'Good morning'
      : now.hour < 17
          ? 'Good afternoon'
          : 'Good evening';

  @override
  State<WarehouseDashboardPage> createState() => _WarehouseDashboardPageState();
}

class _WarehouseDashboardPageState extends State<WarehouseDashboardPage> {
  final _panel = GlobalKey<WarehouseHomePanelState>();
  late final WarehouseStockApi _api = widget.api ?? sl<WarehouseStockApi>();

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final name = AppGlobals.storagenew.getString('Username') ?? '';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CustomGradientAppBar(
        title: 'Warehouse',
        isTablet: isTablet,
        actions: [
          NotificationBellButton(isTablet: isTablet),
          // owner 2026-12-09: Incident Reports on every role's home
          IrReportButton(isTablet: isTablet),
          ModeSwitchButton(isTablet: isTablet),
          IconButton(
            tooltip: 'Sign out',
            icon: Icon(Icons.exit_to_app, size: isTablet ? 32 : 30),
            onPressed: () => AuthHelper.logout(context),
          ),
          if (isTablet) const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _panel.currentState?.reload(),
          child: ListView(
            padding: EdgeInsets.all(isTablet ? 24 : 16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Palette.blue700, Palette.blue400]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      name.isEmpty
                          ? WarehouseDashboardPage.greeting(DateTime.now())
                          : '${WarehouseDashboardPage.greeting(DateTime.now())}, $name',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Take a photo of the cargo and say where it is stored.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                ]),
              ),
              const SizedBox(height: 20),
              WarehouseHomePanel(key: _panel, api: _api, testApi: widget.api),
            ],
          ),
        ),
      ),
    );
  }
}

/// The warehouse home's working part (owner 2026-11-17), also on the GM dashboard's Warehouse tab (owner 2026-12-09):
/// a job number search (opens Stored searched for the job), Stock in and Stored cargo, and the warehouse board.
class WarehouseHomePanel extends StatefulWidget {
  const WarehouseHomePanel({super.key, required this.api, this.testApi});

  final WarehouseStockApi api;

  /// The api handed to Warehouse Stock In (null = the registered one; tests pass theirs).
  final WarehouseStockApi? testApi;

  @override
  State<WarehouseHomePanel> createState() => WarehouseHomePanelState();
}

class WarehouseHomePanelState extends State<WarehouseHomePanel> {
  final _job = TextEditingController();
  String? _message;
  final _board = GlobalKey<WarehouseBoardViewState>();

  @override
  void dispose() {
    _job.dispose();
    super.dispose();
  }

  /// Reads the board again (pull to refresh).
  Future<void> reload() async => _board.currentState?.reload();

  /// Opens Warehouse Stock In; the board reads again when the person comes back.
  Future<void> _open(int tab, {String search = ''}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => WarehouseStockPage(api: widget.testApi, initialTab: tab, initialSearch: search)));
    _board.currentState?.reload();
  }

  void _findJob() {
    final job = warehouseCleanJobNo(_job.text);
    if (job.isEmpty) {
      setState(() => _message = 'Type a job number first.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _message = null);
    _open(1, search: job);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const Key('warehouse_job_search'),
              controller: _job,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              maxLength: 50,
              onChanged: (_) {
                if (_message != null) setState(() => _message = null);
              },
              onSubmitted: (_) => _findJob(),
              decoration: InputDecoration(
                labelText: 'Find a job',
                hintText: 'Type the job number, e.g. MY002606803',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                counterText: '',
                errorText: _message,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('warehouse_job_search_go'),
              onPressed: _findJob,
              child: const Text('Search'),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        _BigButton(
          key: const Key('warehouse_stock_in'),
          icon: Icons.add_a_photo_outlined,
          title: 'Stock in',
          subtitle: 'Pick the job, take the photo, save',
          onTap: () => _open(0),
        ),
        const SizedBox(height: 14),
        _BigButton(
          key: const Key('warehouse_stored'),
          icon: Icons.inventory_2_outlined,
          title: 'Stored cargo',
          subtitle: 'What is in the warehouse, with photo and label',
          onTap: () => _open(1),
        ),
        const SizedBox(height: 24),
        WarehouseBoardView(key: _board, api: widget.api, onOpenJob: (jobNo) => _open(1, search: jobNo)),
      ]);
}

class _BigButton extends StatelessWidget {
  const _BigButton({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: Row(children: [
              Icon(icon, size: 40, color: Palette.blue700),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                ]),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Palette.blue700),
            ]),
          ),
        ),
      );
}
