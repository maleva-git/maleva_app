import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Vessel Schedule on the shared Java API the web page uses (change `vessel-schedule-tab`):
/// `/api/vessel-entries` (rows, save, a row's open job legs, a row's time changes) and
/// `/api/vessel-time-changes` (changed times waiting to be marked Seen). Answers are read as Java sends them.
class VesselScheduleApi {
  VesselScheduleApi(this._dio);

  final Dio _dio;

  Future<dynamic> _data(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// The company's vessel rows, each with its open job count and the port's own time.
  Future<List<Map<String, dynamic>>> list() async =>
      JsonRead.listOfMaps(await _data(() => _dio.get<dynamic>('/api/vessel-entries')));

  /// Saves rows together; [rows] are whole rows as `POST /api/vessel-entries/save` wants them.
  Future<void> save(List<Map<String, dynamic>> rows) async {
    await _data(() => _dio.post<dynamic>('/api/vessel-entries/save', data: {'rows': rows}));
  }

  /// Every open job leg on the row's vessel, the same voyage marked.
  Future<List<Map<String, dynamic>>> jobLegs(int id) async =>
      JsonRead.listOfMaps(await _data(() => _dio.get<dynamic>('/api/vessel-entries/$id/job-legs')));

  /// The row's time changes, newest first.
  Future<List<Map<String, dynamic>>> history(int id) async =>
      JsonRead.listOfMaps(await _data(() => _dio.get<dynamic>('/api/vessel-entries/$id/history')));

  /// The company's changed times not marked Seen yet.
  Future<List<Map<String, dynamic>>> openTimeChanges() async =>
      JsonRead.listOfMaps(await _data(() => _dio.get<dynamic>('/api/vessel-time-changes/open')));

  /// Marks my changes seen; the server leaves ids that are not mine as they are.
  Future<void> markSeen(List<int> ids) async {
    await _data(() => _dio.post<dynamic>('/api/vessel-time-changes/seen', data: {'ids': ids}));
  }
}
