import 'package:flutter/material.dart';
import 'package:maleva/core/fuel/fuel_entry_api.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/widgets/ui/formats.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/ceo_dashboard_cubit.dart';
import '../data/ceo_fuel_compare.dart';
import 'ceo_look.dart';
import 'ceo_super_reports_tabs.dart';
import 'ceo_tab_kit.dart';
import 'ceo_widgets.dart';

const _driverColor = Color(0xFF1D4ED8); // blue-700
const _petronColor = Color(0xFFC2410C); // orange-700
const _gpsColor = Color(0xFF047857); // emerald-700
const _more = Color(0xFFE11D48); // rose-600: Petron billed more
const _less = Color(0xFF059669); // emerald-600: Petron billed less

String _litres(double v) => '${Fmt.rm(v).substring(3)} L';
String _signed(double v, String text) => v > 0 ? '+$text' : text;

/// Fuel of the CEO period, truck by truck (owner 2026-11-19, the web "Fuel by Truck" tab): what the driver
/// entered in the app, what Petron billed and what the GPS saw go into the tank, in litres and RM, with Petron
/// against the other two. Red = Petron billed more. A truck opens its fills. Read only, from `/api/fuel-entries`.
class CeoFuelCompareTab extends StatelessWidget {
  const CeoFuelCompareTab({super.key, required this.api});

  /// Asked for on the first load, so the screen can be built before the tab is opened.
  final FuelEntryApi Function() api;

  @override
  Widget build(BuildContext context) => CeoLoader<List<FuelFill>>(
        header: const CeoPeriodBar(),
        keyOf: (c) => c.read<CeoDashboardCubit>().range.toString(),
        load: (c) async {
          final (from, to) = c.read<CeoDashboardCubit>().range;
          return (await api().list(fromDate: from, toDate: to)).map(FuelFill.fromJava).toList();
        },
        builder: (context, fills) {
          if (fills.isEmpty) return const CeoEmpty(text: 'No fuel entries in this period');
          final trucks = FuelCompare.byTruck(fills);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FuelCompareCard(
              key: const Key('ceo_fuel_total'),
              title: 'All trucks',
              subtitle: '${ceoCount(trucks.length)} trucks · ${ceoCount(fills.length)} fills',
              compare: FuelCompare(fills),
              strong: true,
            ),
            const SizedBox(height: 8),
            Text('Red = Petron billed more. Green = Petron billed less.\nA difference counts only the fills '
                'where both figures are entered. Tap a truck for its fills.',
                textAlign: TextAlign.center, style: AppTypography.badgeText(color: CeoLook.slate500)),
            const SizedBox(height: 10),
            for (final t in trucks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FuelCompareCard(
                  key: Key('ceo_fuel_truck_${t.truckId}'),
                  title: t.truckName,
                  subtitle: '${ceoCount(t.fills.length)} ${t.fills.length == 1 ? 'fill' : 'fills'} · tap for each fill',
                  compare: t,
                  onTap: () => _showFills(context, t),
                ),
              ),
          ]);
        },
      );

  static void _showFills(BuildContext context, FuelCompare truck) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: CeoLook.slate50,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (_, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
            children: [
              Text('${truck.truckName} · ${ceoCount(truck.fills.length)} fills',
                  style: AppTypography.heading2(color: CeoLook.slate900, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              for (final f in truck.fills)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FuelCompareCard(
                    key: Key('ceo_fuel_fill_${f.id}'),
                    title: Fmt.dMonY(f.date),
                    subtitle: [f.number, f.driverName].where((s) => s.isNotEmpty).join(' · '),
                    compare: FuelCompare([f]),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// One card: the three sources in litres and RM, then Petron against the driver and against the GPS.
class FuelCompareCard extends StatelessWidget {
  const FuelCompareCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.compare,
    this.onTap,
    this.strong = false,
  });

  final String title;
  final String subtitle;
  final FuelCompare compare;
  final VoidCallback? onTap;

  /// The total card: an amber border.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = compare;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          decoration: strong
              ? CeoLook.card().copyWith(border: Border.all(color: CeoLook.amber500, width: 1.5))
              : CeoLook.card(),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.local_shipping_rounded, size: 16, color: CeoLook.amber800),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyLarge(color: CeoLook.slate900, fontWeight: FontWeight.w800)),
              ),
              if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 18, color: CeoLook.slate400),
            ]),
            if (subtitle.isNotEmpty)
              Text(subtitle, style: AppTypography.badgeText(color: CeoLook.slate500)),
            const SizedBox(height: 8),
            _line(Icons.smartphone_rounded, 'Driver app', _driverColor, c.driver, c.hasDriver),
            _line(Icons.local_gas_station_rounded, 'Petron', _petronColor, c.petron, c.hasPetron),
            _line(Icons.satellite_alt_rounded, 'GPS', _gpsColor, c.gps, c.hasGps),
            const Divider(height: 14, color: CeoLook.slate200),
            _difference('Petron − Driver', c.petronVsDriver, c.hasPetron && c.hasDriver),
            _difference('Petron − GPS', c.petronVsGps, c.hasPetron && c.hasGps),
          ]),
        ),
      ),
    );
  }

  Widget _row(Widget label, String litres, String amount, Color color, {FontWeight weight = FontWeight.w700}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(children: [
          Expanded(flex: 10, child: label),
          Expanded(
            flex: 9,
            child: Text(litres,
                textAlign: TextAlign.right,
                maxLines: 1,
                style: AppTypography.bodySmall(color: color, fontWeight: weight)),
          ),
          Expanded(
            flex: 11,
            child: Text(amount,
                textAlign: TextAlign.right,
                maxLines: 1,
                style: AppTypography.bodySmall(color: color, fontWeight: weight)),
          ),
        ]),
      );

  Widget _line(IconData icon, String label, Color color, FuelSide side, bool has) => _row(
        Row(children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label,
                maxLines: 1, style: AppTypography.bodySmall(color: color, fontWeight: FontWeight.w700)),
          ),
        ]),
        has ? _litres(side.litres) : 'not entered',
        has ? Fmt.rm(side.amount) : '—',
        has ? CeoLook.slate800 : CeoLook.slate400,
      );

  Widget _difference(String label, FuelSide side, bool has) {
    final color = !has || side.litres == 0 ? CeoLook.slate500 : (side.litres > 0 ? _more : _less);
    return _row(
      Text(label, maxLines: 1, style: AppTypography.bodySmall(color: CeoLook.slate600, fontWeight: FontWeight.w700)),
      has ? _signed(side.litres, _litres(side.litres)) : '—',
      has ? _signed(side.amount, Fmt.rm(side.amount)) : '—',
      color,
      weight: FontWeight.w900,
    );
  }
}
