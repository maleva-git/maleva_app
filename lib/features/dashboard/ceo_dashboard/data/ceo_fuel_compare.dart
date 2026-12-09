import 'package:maleva/core/utils/json_read.dart';

/// Litres and money of one source (driver app, Petron or GPS), or of a difference.
class FuelSide {
  const FuelSide([this.litres = 0, this.amount = 0]);

  final double litres;
  final double amount;

  FuelSide plus(double l, double a) => FuelSide(_round2(litres + l), _round2(amount + a));
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// One fuel entry as the shared Java `/api/fuel-entries` list answers it: `aliter` / `aAmount` (the driver's
/// entry), `pliter` / `pAmount` (Petron), `gliter` / `gAmount` (GPS).
class FuelFill {
  const FuelFill({
    required this.id,
    required this.number,
    required this.date,
    required this.truckId,
    required this.truckName,
    required this.driverName,
    required this.driver,
    required this.petron,
    required this.gps,
  });

  factory FuelFill.fromJava(Map<String, dynamic> json) {
    dynamic f(String key) => JsonRead.field(json, key);
    double n(String key) => JsonRead.number(f(key));
    final truck = JsonRead.string(f('truckName')).trim();
    return FuelFill(
      id: JsonRead.integer(f('id')),
      number: JsonRead.string(f('cNumberDisplay')),
      date: JsonRead.date(f('saleDate')),
      truckId: JsonRead.integer(f('truckRefId')),
      truckName: truck.isEmpty ? 'NO TRUCK' : truck,
      driverName: JsonRead.string(f('driverName')).trim(),
      driver: FuelSide(n('aliter'), n('aAmount')),
      petron: FuelSide(n('pliter'), n('pAmount')),
      gps: FuelSide(n('gliter'), n('gAmount')),
    );
  }

  final int id;
  final String number;
  final DateTime? date;
  final int truckId;
  final String truckName;
  final String driverName;
  final FuelSide driver;
  final FuelSide petron;
  final FuelSide gps;
}

/// Fuel from the three sources and Petron against the other two, for one fill, one truck or the whole period
/// (owner 2026-11-19, the web `fuelCompare.ts`). A difference counts only the fills where both figures are
/// entered, so a missing Petron or GPS figure is never shown as a loss. Positive = Petron billed more.
class FuelCompare {
  FuelCompare(Iterable<FuelFill> fills, {this.truckId = 0, this.truckName = ''}) : fills = fills.toList() {
    for (final f in this.fills) {
      driver = driver.plus(f.driver.litres, f.driver.amount);
      petron = petron.plus(f.petron.litres, f.petron.amount);
      gps = gps.plus(f.gps.litres, f.gps.amount);
      final hasPetron = f.petron.litres > 0;
      if (hasPetron) petronFills++;
      if (f.gps.litres > 0) gpsFills++;
      if (hasPetron && f.driver.litres > 0) {
        petronVsDriver =
            petronVsDriver.plus(f.petron.litres - f.driver.litres, f.petron.amount - f.driver.amount);
      }
      if (hasPetron && f.gps.litres > 0) {
        petronVsGps = petronVsGps.plus(f.petron.litres - f.gps.litres, f.petron.amount - f.gps.amount);
      }
    }
  }

  final int truckId;
  final String truckName;
  final List<FuelFill> fills;
  FuelSide driver = const FuelSide();
  FuelSide petron = const FuelSide();
  FuelSide gps = const FuelSide();
  int petronFills = 0;
  int gpsFills = 0;
  FuelSide petronVsDriver = const FuelSide();
  FuelSide petronVsGps = const FuelSide();

  bool get hasDriver => driver.litres > 0 || driver.amount > 0;
  bool get hasPetron => petronFills > 0;
  bool get hasGps => gpsFills > 0;

  /// Per truck, the biggest Petron-over-GPS amount first, then the biggest Petron-over-driver amount.
  static List<FuelCompare> byTruck(Iterable<FuelFill> fills) {
    final groups = <int, List<FuelFill>>{};
    for (final f in fills) {
      groups.putIfAbsent(f.truckId, () => []).add(f);
    }
    final trucks = [
      for (final g in groups.entries) FuelCompare(g.value, truckId: g.key, truckName: g.value.first.truckName),
    ];
    trucks.sort((a, b) {
      final gps = b.petronVsGps.amount.compareTo(a.petronVsGps.amount);
      if (gps != 0) return gps;
      final driver = b.petronVsDriver.amount.compareTo(a.petronVsDriver.amount);
      return driver != 0 ? driver : a.truckName.compareTo(b.truckName);
    });
    return trucks;
  }
}
