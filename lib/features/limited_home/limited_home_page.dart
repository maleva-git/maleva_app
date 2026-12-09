import 'package:flutter/material.dart';
import 'package:maleva/core/config/app_config.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/purchase_requests/view/purchase_requests_page.dart';
import 'package:maleva/features/truck_driver_details/truck_driver_details_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_board.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_page.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_parts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'limited_access_api.dart';

/// The home of a ZB entry sign-in (role 1800) and any other limited role (owner 2026-12-04, change
/// warehouse-job-ports): the same dashboard as the web `/my-home`.
///
/// - **My work**: one big button for every page of the person's access packs (`/api/limited-access/me`, the web's
///   call), so the Super Admin's Limited Roles choices show here too. Pages the app has open in the app (Truck & Driver
///   Details, Warehouse Stock In, Purchase Requests); the others (New ZB Entry, ZB List ...) open the web page.
/// - **My warehouse** (the Warehouse extra job): Stock in, Stored cargo and the warehouse board: in store, today in /
///   out, waiting long, missing stock in with its jobs, ships coming, today, the last 7 days. The server keeps all of
///   it to the person's own port(s).
///
/// No bell or side menu: a limited sign-in is refused those APIs.
class LimitedHomePage extends StatefulWidget {
  const LimitedHomePage({super.key, this.accessApi, this.warehouseApi, this.openWeb});

  /// For tests; the app uses the registered APIs and opens the browser.
  final LimitedAccessApi? accessApi;
  final WarehouseStockApi? warehouseApi;
  final Future<void> Function(String url)? openWeb;

  /// The web page for [path] ("/Billing/zbview" → "https://maleva.my/Billing/zbview").
  static String webUrl(String path) => '${AppConfig.webBaseUrl}${path.startsWith('/') ? path : '/$path'}';

  /// The app screen for a web page path, or null when the app does not have it (then the web page opens).
  static Widget? appScreenFor(String path) {
    final p = path.toLowerCase();
    if (p.startsWith('/truck-driver-details')) return const TruckDriverDetailsPage();
    if (p.startsWith('/warehouse-stock-in')) return const WarehouseStockPage();
    if (p.startsWith('/purchase-requests')) return const PurchaseRequestsPage();
    return null;
  }

  static IconData iconFor(String path) {
    final p = path.toLowerCase();
    if (p.startsWith('/billing/zbview')) return Icons.note_add_outlined;
    if (p.startsWith('/billing/zballview')) return Icons.list_alt_outlined;
    if (p.startsWith('/truck-driver-details')) return Icons.local_shipping_outlined;
    if (p.startsWith('/warehouse-stock-in')) return Icons.inventory_2_outlined;
    if (p.startsWith('/customermaster')) return Icons.people_outline;
    if (p.startsWith('/purchase-requests')) return Icons.shopping_cart_outlined;
    return Icons.description_outlined;
  }

  static String greeting(DateTime now) => now.hour < 12
      ? 'Good morning'
      : now.hour < 17
          ? 'Good afternoon'
          : 'Good evening';

  @override
  State<LimitedHomePage> createState() => _LimitedHomePageState();
}

class _LimitedHomePageState extends State<LimitedHomePage> {
  late final LimitedAccessApi _accessApi = widget.accessApi ?? sl<LimitedAccessApi>();
  late final WarehouseStockApi _warehouseApi = widget.warehouseApi ?? sl<WarehouseStockApi>();
  final _board = GlobalKey<WarehouseBoardViewState>();

  MyLimitedAccess? _access;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final access = await _accessApi.me();
      if (mounted) setState(() => _access = access);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Limited home');
      if (mounted) setState(() => _error = 'Could not load your pages. Pull down or tap Try again.');
    }
  }

  Future<void> _refresh() async {
    await _load();
    _board.currentState?.reload();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    _board.currentState?.reload();
  }

  Future<void> _openItem(LimitedMenuItem item) async {
    final screen = LimitedHomePage.appScreenFor(item.path);
    if (screen != null) return _push(screen);
    final url = LimitedHomePage.webUrl(item.path);
    if (widget.openWeb != null) return widget.openWeb!(url);
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }

  void _openWarehouse(int tab, {String search = ''}) =>
      _push(WarehouseStockPage(api: widget.warehouseApi, initialTab: tab, initialSearch: search));

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final name = AppGlobals.storagenew.getString('Username') ?? '';
    final access = _access;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CustomGradientAppBar(
        title: 'Home',
        isTablet: isTablet,
        actions: [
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
          onRefresh: _refresh,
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
                          ? LimitedHomePage.greeting(DateTime.now())
                          : '${LimitedHomePage.greeting(DateTime.now())}, $name',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Pick what you want to do.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                ]),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                WarehouseErrorBox(_error!, onRetry: _load)
              else if (access == null)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (access.packs.isEmpty)
                const _Note('No pages yet. Please ask the Super Admin to give your role access.')
              else ...[
                const _Heading('My work'),
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
                  final w = (c.maxWidth - (cols - 1) * 12) / cols;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final pack in access.packs)
                      for (final item in pack.menu)
                        SizedBox(
                          width: w,
                          child: _WorkButton(
                            key: ValueKey('home-${item.path}'),
                            icon: LimitedHomePage.iconFor(item.path),
                            title: item.label,
                            subtitle: LimitedHomePage.appScreenFor(item.path) == null
                                ? '${pack.label} · opens on the web'
                                : pack.label,
                            web: LimitedHomePage.appScreenFor(item.path) == null,
                            onTap: () => _openItem(item),
                          ),
                        ),
                  ]);
                }),
                if (access.has(MyLimitedAccess.warehousePack)) ...[
                  const SizedBox(height: 24),
                  const _Heading('My warehouse'),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('home-stock-in'),
                        onPressed: () => _openWarehouse(0),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Stock in'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('home-stored'),
                        onPressed: () => _openWarehouse(1),
                        icon: const Icon(Icons.inventory_2_outlined),
                        label: const Text('Stored cargo'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  WarehouseBoardView(
                      key: _board, api: _warehouseApi, onOpenJob: (jobNo) => _openWarehouse(1, search: jobNo)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: Color(0xFF64748B))),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF475569))),
      );
}

class _WorkButton extends StatelessWidget {
  const _WorkButton(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.web,
      required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool web;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 28, color: Palette.blue700),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                ]),
              ),
              Icon(web ? Icons.open_in_new : Icons.arrow_forward_ios_rounded, size: 16, color: Palette.blue700),
            ]),
          ),
        ),
      );
}
