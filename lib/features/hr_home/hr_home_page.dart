import 'package:flutter/material.dart';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';
import 'package:go_router/go_router.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/fleet/fleet_maintenance.dart';
import 'package:maleva/core/fleet/fleet_maintenance_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/auth/presentation/mode_switch_button.dart';
import 'package:maleva/features/notifications/notification_bell.dart';

import 'fleet_expiry_page.dart';
import 'license_master_page.dart';

/// The home of an HR sign-in (role 800, owner 2026-11-27).
const String hrHomePath = '/dashboard/hr';

/// HR home on the phone, like the web's `/dashboard/hr`: headcount, leave today and documents (the same
/// `/api/home-metrics/people`), then Driver Maintenance and Truck Maintenance with their live red / yellow counts
/// (`/api/fleet/maintenance-dashboard`), then "All HR tabs" for the full dashboard HR had before (masters, leave,
/// reports), so nothing is lost. Read only.
class HrHomePage extends StatefulWidget {
  const HrHomePage({super.key, this.api, this.onOpenAllTabs, this.onOpenLicences});

  /// For tests; the page uses the registered [FleetMaintenanceApi].
  final FleetMaintenanceApi? api;

  /// For tests; opens `/dashboard/admin` otherwise.
  final VoidCallback? onOpenAllTabs;

  /// For tests; opens [LicenseMasterPage] otherwise.
  final VoidCallback? onOpenLicences;

  static String greeting(DateTime now) => now.hour < 12
      ? 'Good morning'
      : now.hour < 17
          ? 'Good afternoon'
          : 'Good evening';

  @override
  State<HrHomePage> createState() => _HrHomePageState();
}

class _HrHomePageState extends State<HrHomePage> {
  late final FleetMaintenanceApi _api = widget.api ?? sl<FleetMaintenanceApi>();
  late Future<PeopleHome> _people = _api.peopleHome();
  late Future<FleetMaintenance> _fleet = _api.dashboard();

  Future<void> _reload() async {
    final people = _api.peopleHome();
    final fleet = _api.dashboard();
    setState(() {
      _people = people;
      _fleet = fleet;
    });
    // Errors are shown on the cards; pull-to-refresh only waits.
    await Future.wait<Object?>([people.then<Object?>((v) => v, onError: (_) => null), fleet.then<Object?>((v) => v, onError: (_) => null)]);
  }

  Future<void> _openBoard(ExpiryEntity focus) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FleetExpiryPage(focus: focus, api: widget.api)));
    if (mounted) _reload();
  }

  void _openLicences() => widget.onOpenLicences != null
      ? widget.onOpenLicences!()
      : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LicenseMasterPage()));

  void _openAllTabs() => widget.onOpenAllTabs != null ? widget.onOpenAllTabs!() : context.push('/dashboard/admin');

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final name = AppGlobals.storagenew.getString('Username') ?? '';
    return Scaffold(
      backgroundColor: Px.page,
      appBar: CustomGradientAppBar(
        title: 'Human Resources',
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
          onRefresh: _reload,
          child: LayoutBuilder(builder: (context, c) {
            final side = c.maxWidth > 760 ? (c.maxWidth - 720) / 2 : 14.0;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(side, 14, side, 28),
              children: [
                PHero(
                  label: name.isEmpty ? HrHomePage.greeting(DateTime.now()) : '${HrHomePage.greeting(DateTime.now())}, $name',
                  value: 'Your people today',
                  footnote: 'Headcount, leave and documents for your company',
                  icon: Icons.groups_rounded,
                ),
                const PSection('People'),
                _PeopleStats(future: _people),
                const PSection('Fleet compliance', subtitle: 'Overdue or due within 10 days'),
                _FleetTiles(future: _fleet, onOpen: _openBoard),
                const PSection('More'),
                // owner 2026-11-30: the same License Master button as the web HR dashboard
                PCard(
                  key: const Key('hr_license_master'),
                  onTap: _openLicences,
                  child: Row(children: [
                    const PIcon(Icons.verified_rounded, tone: Tone.red, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('License Master', style: Px.title),
                        const SizedBox(height: 2),
                        Text('Company licences and agreements with their expiry', style: Px.small),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Px.muted),
                  ]),
                ),
                const SizedBox(height: 10),
                PCard(
                  key: const Key('hr_all_tabs'),
                  onTap: _openAllTabs,
                  child: Row(children: [
                    const PIcon(Icons.dashboard_customize_rounded, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('All HR tabs', style: Px.title),
                        const SizedBox(height: 2),
                        Text('Employee, driver and truck masters, leave, fuel and GPS reports', style: Px.small),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Px.muted),
                  ]),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _PeopleStats extends StatelessWidget {
  const _PeopleStats({required this.future});

  final Future<PeopleHome> future;

  @override
  Widget build(BuildContext context) => FutureBuilder<PeopleHome>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) return _CardError('The HR numbers could not be loaded: ${snap.error}');
          final p = snap.data;
          String v(int Function(PeopleHome) f) => p == null ? '…' : '${f(p)}';
          return Column(children: [
            PStatRow(children: [
              PStat(label: 'Active employees', value: v((p) => p.activeEmployees), icon: Icons.badge_rounded, tone: Tone.blue),
              PStat(label: 'Active drivers', value: v((p) => p.activeDrivers), icon: Icons.drive_eta_rounded, tone: Tone.green),
            ]),
            const SizedBox(height: 10),
            PStatRow(children: [
              PStat(
                label: 'On leave today',
                value: v((p) => p.employeesOnLeaveToday + p.driversOnLeaveToday),
                footnote: p == null ? null : '${p.employeesOnLeaveToday} staff · ${p.driversOnLeaveToday} drivers',
                icon: Icons.beach_access_rounded,
                tone: Tone.amber,
              ),
              PStat(
                label: 'Documents expired',
                value: v((p) => p.documentsExpired),
                footnote: p == null ? null : '${p.documentsDueIn30Days} due in 30 days',
                icon: Icons.description_rounded,
                tone: (p?.documentsExpired ?? 0) > 0 ? Tone.red : Tone.green,
              ),
            ]),
          ]);
        },
      );
}

class _FleetTiles extends StatelessWidget {
  const _FleetTiles({required this.future, required this.onOpen});

  final Future<FleetMaintenance> future;
  final ValueChanged<ExpiryEntity> onOpen;

  @override
  Widget build(BuildContext context) => FutureBuilder<FleetMaintenance>(
        future: future,
        builder: (context, snap) {
          final data = snap.data;
          final failed = snap.hasError;
          Widget tile(ExpiryEntity e) => _BoardTile(
                key: Key(e == ExpiryEntity.driver ? 'hr_driver_maintenance' : 'hr_truck_maintenance'),
                entity: e,
                data: data,
                failed: failed,
                onTap: () => onOpen(e),
              );
          return Column(children: [tile(ExpiryEntity.driver), const SizedBox(height: 10), tile(ExpiryEntity.truck)]);
        },
      );
}

/// A big button into one board, with its red (expired + within 5 days) and yellow (within 10 days) counts.
class _BoardTile extends StatelessWidget {
  const _BoardTile({super.key, required this.entity, required this.data, required this.failed, required this.onTap});

  final ExpiryEntity entity;
  final FleetMaintenance? data;
  final bool failed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDriver = entity == ExpiryEntity.driver;
    final d = data;
    final red = d == null ? 0 : d.count(entity, ExpirySeverity.expired) + d.count(entity, ExpirySeverity.critical);
    final yellow = d == null ? 0 : d.count(entity, ExpirySeverity.warning);
    final caption = failed
        ? 'Could not load the counts — tap to try'
        : d == null
            ? 'Loading…'
            : isDriver
                ? '${d.driversNeedingAttention} of ${d.activeDrivers} drivers need attention'
                : '${d.trucksNeedingAttention} of ${d.activeTrucks} trucks need attention';
    return PCard(
      onTap: onTap,
      child: Row(children: [
        PIcon(isDriver ? Icons.badge_rounded : Icons.local_shipping_rounded, tone: isDriver ? Tone.blue : Tone.orange, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isDriver ? 'Driver Maintenance' : 'Truck Maintenance', style: Px.title),
            const SizedBox(height: 2),
            Text(isDriver ? 'Licences, GDLs, port passes' : 'Truck and trailer papers, servicing', style: Px.small),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (d != null) ...[
                PChip('$red red', tone: red > 0 ? Tone.red : Tone.green, dot: true),
                PChip('$yellow yellow', tone: yellow > 0 ? Tone.amber : Tone.green, dot: true),
              ],
            ]),
            const SizedBox(height: 4),
            Text(caption, style: Px.t(12, color: failed ? Px.red : Px.sub)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: Px.muted),
      ]),
    );
  }
}

class _CardError extends StatelessWidget {
  const _CardError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) =>
      PCard(color: Px.redSoft, child: Text(message, style: Px.t(13, weight: FontWeight.w600, color: Px.red)));
}
