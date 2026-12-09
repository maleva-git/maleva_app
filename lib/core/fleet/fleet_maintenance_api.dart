import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'fleet_maintenance.dart';

/// The HR home's numbers (backend `PeopleHome`, `GET /api/home-metrics/people`; company from the token).
class PeopleHome {
  const PeopleHome({
    required this.activeEmployees,
    required this.activeDrivers,
    required this.employeesOnLeaveToday,
    required this.driversOnLeaveToday,
    required this.documentsExpired,
    required this.documentsDueIn30Days,
  });

  factory PeopleHome.fromJson(Map<String, dynamic> j) => PeopleHome(
        activeEmployees: JsonRead.integer(j['activeEmployees']),
        activeDrivers: JsonRead.integer(j['activeDrivers']),
        employeesOnLeaveToday: JsonRead.integer(j['employeesOnLeaveToday']),
        driversOnLeaveToday: JsonRead.integer(j['driversOnLeaveToday']),
        documentsExpired: JsonRead.integer(j['documentsExpired']),
        documentsDueIn30Days: JsonRead.integer(j['documentsDueIn30Days']),
      );

  final int activeEmployees;
  final int activeDrivers;
  final int employeesOnLeaveToday;
  final int driversOnLeaveToday;
  final int documentsExpired;
  final int documentsDueIn30Days;
}

/// The shared Java endpoints the web's HR, Truck Maintenance and Driver Maintenance dashboards use. Read only.
/// A refusal is an `ApiFailure` with the server's message.
class FleetMaintenanceApi {
  FleetMaintenanceApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  /// The web's window: anything overdue, red inside 5 days, yellow inside 10.
  static const int horizonDays = 10;
  static const int criticalDays = 5;

  Future<FleetMaintenance> dashboard() async {
    final data = await _get('/api/fleet/maintenance-dashboard', {
      'companyRefId': _companyId(),
      'horizonDays': horizonDays,
      'criticalDays': criticalDays,
    });
    return FleetMaintenance.fromJson(JsonRead.map(data));
  }

  Future<PeopleHome> peopleHome() async => PeopleHome.fromJson(JsonRead.map(await _get('/api/home-metrics/people', null)));

  Future<dynamic> _get(String path, Map<String, dynamic>? query) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: query);
      return JavaResponse.data(response.data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
