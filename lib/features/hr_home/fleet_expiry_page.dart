import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/fleet/fleet_maintenance.dart';
import 'package:maleva/core/fleet/fleet_maintenance_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';

/// Driver Maintenance / Truck Maintenance on the phone (owner 2026-11-27), the same board as the web's
/// `/dashboard/driver-maintenance` and `/dashboard/maintenance`: what is overdue or due inside 10 days, in traffic
/// light colours, one card per driver or truck. [focus] decides which list opens first and which records the
/// three counters count; the other list is one tap away. Read only.
class FleetExpiryPage extends StatefulWidget {
  const FleetExpiryPage({super.key, required this.focus, this.api});

  final ExpiryEntity focus;

  /// For tests; the page uses the registered [FleetMaintenanceApi].
  final FleetMaintenanceApi? api;

  @override
  State<FleetExpiryPage> createState() => _FleetExpiryPageState();
}

class _FleetExpiryPageState extends State<FleetExpiryPage> {
  late final FleetMaintenanceApi _api = widget.api ?? sl<FleetMaintenanceApi>();
  late ExpiryEntity _showing = widget.focus;
  late Future<FleetMaintenance> _load = _api.dashboard();

  /// Null = all; otherwise only this severity (tap a counter again to clear).
  ExpirySeverity? _filter;

  bool get _drivers => widget.focus == ExpiryEntity.driver;

  Future<void> _reload() async {
    final next = _api.dashboard();
    setState(() => _load = next);
    await next.catchError((_) => FleetMaintenance.fromJson(const {}));
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      backgroundColor: Px.page,
      appBar: CustomGradientAppBar(
        title: _drivers ? 'Driver Maintenance' : 'Truck Maintenance',
        isTablet: isTablet,
        showBackButton: true,
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _reload)],
      ),
      body: FutureBuilder<FleetMaintenance>(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: Px.brand));
          }
          if (snap.hasError) return _ErrorView(message: '${snap.error}', onRetry: _reload);
          return RefreshIndicator(onRefresh: _reload, child: _board(snap.data!, isTablet));
        },
      ),
    );
  }

  Widget _board(FleetMaintenance data, bool isTablet) {
    final focus = widget.focus;
    final visible = data.of(_showing).where((a) => _filter == null || a.severity == _filter);
    final groups = groupByEntity(visible);
    final driverAlerts = data.of(ExpiryEntity.driver);

    return LayoutBuilder(builder: (context, c) {
      final side = c.maxWidth > 760 ? (c.maxWidth - 720) / 2 : 14.0;
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, 14, side, 28),
        children: [
          // Header: what the page answers, and how many records need attention.
          PCard(
            child: Row(children: [
              PIcon(_drivers ? Icons.badge_rounded : Icons.build_circle_rounded, tone: Tone.blue, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_drivers ? 'Licences, GDLs and port passes' : 'Truck papers and servicing', style: Px.title),
                  const SizedBox(height: 2),
                  Text('Overdue or due within ${data.horizonDays} days', style: Px.small),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _drivers
                        ? PChip('${data.driversNeedingAttention} of ${data.activeDrivers} drivers',
                            tone: Tone.grey, icon: Icons.people_alt_rounded)
                        : PChip('${data.trucksNeedingAttention} of ${data.activeTrucks} trucks',
                            tone: Tone.grey, icon: Icons.local_shipping_rounded),
                    if (_drivers)
                      PChip(
                        '${driverAlerts.where((a) => a.kind == ExpiryKind.document).length} licence/GDL · '
                        '${driverAlerts.where((a) => a.kind == ExpiryKind.portPass).length} port passes',
                        tone: Tone.grey,
                      ),
                  ]),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),

          // Traffic light: tap to show only that colour, tap again for all.
          Row(children: [
            for (final s in ExpirySeverity.values) ...[
              if (s != ExpirySeverity.expired) const SizedBox(width: 8),
              Expanded(
                child: _SeverityCard(
                  severity: s,
                  criticalDays: data.criticalDays,
                  horizonDays: data.horizonDays,
                  count: data.count(focus, s),
                  selected: _filter == s,
                  onTap: () => setState(() => _filter = _filter == s ? null : s),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 14),

          PSegments(
            labels: [
              'Drivers (${groupByEntity(data.of(ExpiryEntity.driver)).length})',
              'Trucks (${groupByEntity(data.of(ExpiryEntity.truck)).length})',
            ],
            selected: _showing == ExpiryEntity.driver ? 0 : 1,
            onSelect: (i) => setState(() => _showing = i == 0 ? ExpiryEntity.driver : ExpiryEntity.truck),
          ),
          if (_filter != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _filter = null),
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Show all'),
              ),
            )
          else
            const SizedBox(height: 10),

          if (groups.isEmpty)
            PCard(
              child: PEmpty(
                icon: Icons.verified_rounded,
                title: _showing == ExpiryEntity.driver ? 'No driver needs attention' : 'No truck needs attention',
                subtitle: _filter == null
                    ? 'Nothing overdue or due in the next ${data.horizonDays} days.'
                    : 'Nothing in this colour.',
              ),
            )
          else
            for (final g in groups) _GroupCard(group: g),

          const SizedBox(height: 14),
          const _Legend(),
        ],
      );
    });
  }
}

/// Red for expired and the last few days, yellow for the rest of the window (the web's colours).
Tone _tone(ExpirySeverity s) => s == ExpirySeverity.warning ? Tone.amber : Tone.red;

String _severityTitle(ExpirySeverity s, int criticalDays, int horizonDays) => switch (s) {
      ExpirySeverity.expired => 'Expired',
      ExpirySeverity.critical => 'Within $criticalDays days',
      ExpirySeverity.warning => 'Within $horizonDays days',
    };

class _SeverityCard extends StatelessWidget {
  const _SeverityCard({
    required this.severity,
    required this.criticalDays,
    required this.horizonDays,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final ExpirySeverity severity;
  final int criticalDays;
  final int horizonDays;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(severity);
    final deep = severity == ExpirySeverity.expired;
    final fill = selected ? tone.fg : (deep ? const Color(0xFFFEE4E2) : tone.bg);
    final text = selected ? Colors.white : tone.fg;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tone.fg.withValues(alpha: selected ? 1 : 0.35), width: 1.5),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$count', style: Px.t(26, weight: FontWeight.w800, color: text, height: 1.05)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(_severityTitle(severity, criticalDays, horizonDays),
                  maxLines: 1, style: Px.t(13, weight: FontWeight.w700, color: text)),
            ),
            Text(
              switch (severity) {
                ExpirySeverity.expired => 'Past its date',
                ExpirySeverity.critical => 'Renew now',
                ExpirySeverity.warning => 'Coming up',
              },
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Px.t(11, color: text.withValues(alpha: 0.8)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One driver or truck: colour bar, name, plate / licence, how many items; tap to see each date.
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final ExpiryGroup group;

  static final DateFormat _day = DateFormat('dd MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final tone = _tone(group.worst);
    final isDriver = group.entity == ExpiryEntity.driver;
    // Shadow outside, white Material inside, so the row's tap ripple shows (a coloured box would hide it).
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: Px.shadow),
      child: Material(
        color: Px.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Px.line)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 5, color: tone.fg),
            Expanded(
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.fromLTRB(12, 2, 10, 2),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  leading: PIcon(isDriver ? Icons.person_rounded : Icons.local_shipping_rounded, tone: tone, size: 36),
                  title: Text(group.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(15, weight: FontWeight.w700)),
                  subtitle: Text(
                    [
                      if (group.ref != null && group.ref != group.name) group.ref!,
                      describeDays(group.soonest),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Px.t(12, color: group.soonest < 0 ? Px.red : Px.sub),
                  ),
                  trailing: PChip('${group.alerts.length}', tone: tone),
                  children: [
                    for (var i = 0; i < group.alerts.length; i++) ...[
                      if (i > 0) const PDivider(),
                      _AlertRow(alert: group.alerts[i], day: _day),
                    ],
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.day});

  final ExpiryAlert alert;
  final DateFormat day;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(alert.severity);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: tone.fg, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(alert.category, style: Px.t(14, weight: FontWeight.w600))),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(alert.expiryDate == null ? '—' : day.format(alert.expiryDate!),
              style: Px.t(13, weight: FontWeight.w700)),
          Text(describeDays(alert.daysRemaining), style: Px.t(11, weight: FontWeight.w600, color: tone.fg)),
        ]),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Wrap(spacing: 14, runSpacing: 6, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.warning_amber_rounded, size: 15, color: Px.red),
          const SizedBox(width: 4),
          Text('Red = expired, or 5 days or less left', style: Px.small),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.event_rounded, size: 15, color: Px.amber),
          const SizedBox(width: 4),
          Text('Yellow = due within 10 days', style: Px.small),
        ]),
      ]);
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: PCard(
            color: Px.redSoft,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(message, textAlign: TextAlign.center, style: Px.t(14, weight: FontWeight.w600, color: Px.red)),
              const SizedBox(height: 10),
              FilledButton.icon(
                  onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ]),
          ),
        ),
      );
}
