import 'package:maleva/features/planning/data/js_values.dart';
import 'package:maleva/features/planning/models/fleet_options.dart';
import 'package:maleva/features/planning/models/plan_line.dart';

/// Truck use for the plan on screen, as the web's `truckAllocation` (`utils/truckAllocation.ts`):
/// which picker trucks (the planning fleet) the jobs use, which are still free, and how many jobs
/// still need a truck. Counts the rows as they stand, unsaved edits included.
class PlanTruckUse {
  const PlanTruckUse({required this.fleetSize, required this.fleetUsed, required this.free, required this.jobsWithoutTruck});

  final int fleetSize;

  /// Fleet trucks used by at least one job.
  final int fleetUsed;

  /// Fleet trucks with no job: on the road first, then workshop / sold; by name within each.
  final List<TruckOption> free;
  final int jobsWithoutTruck;

  /// 0-100, share of the fleet in use.
  int get percent => fleetSize == 0 ? 0 : (fleetUsed * 100 / fleetSize).round();

  /// 'WORKSHOP' or 'SOLD' when the truck master says so; null when on the road.
  static String? offRoad(TruckOption truck) {
    final status = Js.text(Js.nn(truck.raw, ['truckStatus', 'TruckStatus'])).trim().toUpperCase();
    return status == 'WORKSHOP' || status == 'SOLD' ? status : null;
  }

  static PlanTruckUse of(List<PlanLine> rows, List<TruckOption> fleet) {
    final used = <int>{};
    var withoutTruck = 0;
    for (final r in rows) {
      if (r.truckRefid > 0) {
        used.add(r.truckRefid);
      } else {
        withoutTruck++;
      }
    }
    final fleetIds = {for (final t in fleet) t.id};
    final free = fleet.where((t) => !used.contains(t.id)).toList()
      ..sort((a, b) {
        final road = (offRoad(a) == null ? 0 : 1).compareTo(offRoad(b) == null ? 0 : 1);
        return road != 0 ? road : a.name.compareTo(b.name);
      });
    return PlanTruckUse(
      fleetSize: fleetIds.length,
      fleetUsed: used.where(fleetIds.contains).length,
      free: free,
      jobsWithoutTruck: withoutTruck,
    );
  }
}
