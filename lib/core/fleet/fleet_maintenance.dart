import 'package:maleva/core/utils/json_read.dart';

/// The company-wide expiry board, read from the shared Java
/// `GET /api/fleet/maintenance-dashboard` exactly as the web's Driver Maintenance
/// and Truck Maintenance dashboards read it (backend `MaintenanceDashboardDto`).
/// Field names are the Java ones; nothing is reshaped for the app.

/// How urgent an alert is. The server decides it from `criticalDays` / `horizonDays`.
enum ExpirySeverity { expired, critical, warning }

/// Which kind of record the alert belongs to.
enum ExpiryEntity { truck, driver }

/// What kind of thing expires: a document (licence, insurance...), a service, or a port pass.
enum ExpiryKind { document, service, portPass, other }

ExpirySeverity _severity(dynamic v) => switch (JsonRead.string(v).toUpperCase()) {
      'EXPIRED' => ExpirySeverity.expired,
      'CRITICAL' => ExpirySeverity.critical,
      _ => ExpirySeverity.warning,
    };

ExpiryKind _kind(dynamic v) => switch (JsonRead.string(v).toUpperCase()) {
      'DOCUMENT' => ExpiryKind.document,
      'SERVICE' => ExpiryKind.service,
      'PORT_PASS' => ExpiryKind.portPass,
      _ => ExpiryKind.other,
    };

/// One date that is overdue or due inside the window (backend `ExpiryAlertDto`).
class ExpiryAlert {
  const ExpiryAlert({
    required this.entity,
    required this.entityId,
    required this.entityName,
    required this.entityRef,
    required this.category,
    required this.kind,
    required this.expiryDate,
    required this.daysRemaining,
    required this.severity,
  });

  factory ExpiryAlert.fromJson(Map<String, dynamic> j) => ExpiryAlert(
        entity: JsonRead.string(j['entityType']).toUpperCase() == 'DRIVER' ? ExpiryEntity.driver : ExpiryEntity.truck,
        entityId: JsonRead.integer(j['entityId']),
        entityName: JsonRead.stringOrNull(j['entityName']),
        entityRef: JsonRead.stringOrNull(j['entityRef']),
        category: JsonRead.string(j['category']),
        kind: _kind(j['group']),
        expiryDate: JsonRead.date(j['expiryDate']),
        daysRemaining: JsonRead.integer(j['daysRemaining']),
        severity: _severity(j['severity']),
      );

  final ExpiryEntity entity;
  final int entityId;
  final String? entityName;

  /// Plate number for a truck, licence number for a driver.
  final String? entityRef;

  /// "Insurance", "Service", "Licence", "PTP Pass" and so on.
  final String category;
  final ExpiryKind kind;
  final DateTime? expiryDate;

  /// Negative once past; zero means it expires today.
  final int daysRemaining;
  final ExpirySeverity severity;
}

/// Everything the board shows, in one call.
class FleetMaintenance {
  const FleetMaintenance({
    required this.horizonDays,
    required this.criticalDays,
    required this.activeTrucks,
    required this.activeDrivers,
    required this.trucksNeedingAttention,
    required this.driversNeedingAttention,
    required this.alerts,
  });

  factory FleetMaintenance.fromJson(Map<String, dynamic> j) => FleetMaintenance(
        horizonDays: JsonRead.integer(j['horizonDays'], fallback: 10),
        criticalDays: JsonRead.integer(j['criticalDays'], fallback: 5),
        activeTrucks: JsonRead.integer(j['activeTrucks']),
        activeDrivers: JsonRead.integer(j['activeDrivers']),
        trucksNeedingAttention: JsonRead.integer(j['trucksNeedingAttention']),
        driversNeedingAttention: JsonRead.integer(j['driversNeedingAttention']),
        alerts: JsonRead.listOfMaps(j['alerts']).map(ExpiryAlert.fromJson).toList(),
      );

  final int horizonDays;
  final int criticalDays;
  final int activeTrucks;
  final int activeDrivers;
  final int trucksNeedingAttention;
  final int driversNeedingAttention;

  /// Most urgent first (the server's order).
  final List<ExpiryAlert> alerts;

  List<ExpiryAlert> of(ExpiryEntity entity) => alerts.where((a) => a.entity == entity).toList();

  /// How many alerts of [entity] have [severity] (the traffic-light counts).
  int count(ExpiryEntity entity, ExpirySeverity severity) =>
      alerts.where((a) => a.entity == entity && a.severity == severity).length;
}

/// One truck or driver with all of its alerts, for the list.
class ExpiryGroup {
  ExpiryGroup._(this.entity, this.entityId, this.name, this.ref, this.worst, this.soonest, this.alerts);

  final ExpiryEntity entity;
  final int entityId;
  final String name;
  final String? ref;

  /// The worst severity across this record's alerts (its colour).
  ExpirySeverity worst;

  /// The fewest days left, to sort records against each other.
  int soonest;
  final List<ExpiryAlert> alerts;
}

/// Groups alerts by truck / driver, the most urgent record first (same rule as the web's `groupByEntity`).
List<ExpiryGroup> groupByEntity(Iterable<ExpiryAlert> alerts) {
  final groups = <String, ExpiryGroup>{};
  for (final a in alerts) {
    final key = '${a.entity.name}-${a.entityId}';
    final g = groups[key];
    if (g == null) {
      groups[key] = ExpiryGroup._(
          a.entity, a.entityId, a.entityName ?? '#${a.entityId}', a.entityRef, a.severity, a.daysRemaining, [a]);
      continue;
    }
    g.alerts.add(a);
    if (a.severity.index < g.worst.index) g.worst = a.severity;
    if (a.daysRemaining < g.soonest) g.soonest = a.daysRemaining;
  }
  return groups.values.toList()..sort((a, b) => a.soonest.compareTo(b.soonest));
}

/// "3 days overdue", "Expires today", "Tomorrow", "In 6 days".
String describeDays(int days) {
  if (days < 0) {
    final n = -days;
    return '$n ${n == 1 ? 'day' : 'days'} overdue';
  }
  if (days == 0) return 'Expires today';
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}
