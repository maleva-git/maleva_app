import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'tr_job_target_models.dart';

/// TR job target (change `tr-job-target`): the shared Java `/api/tr-job-targets`, the same API as the web page.
/// Read only in the app; the targets are set on the web.
class TrJobTargetApi {
  TrJobTargetApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  /// `GET /api/tr-job-targets?from=&to=`: the `ApiResponse` `Data1` summary, as Java sends it.
  Future<Map<String, dynamic>> summary(DateTime from, DateTime to) async => JsonRead.map(await _get(
      '/api/tr-job-targets', {'from': isoDay(from), 'to': isoDay(to), 'companyId': _companyId()}));

  /// `GET /api/tr-job-targets/jobs?day=`: the TR jobs counted on that day.
  Future<List<Map<String, dynamic>>> jobs(DateTime day) async => JsonRead.listOfMaps(
      await _get('/api/tr-job-targets/jobs', {'day': isoDay(day), 'companyId': _companyId()}));

  Future<dynamic> _get(String path, Map<String, dynamic> query) async {
    final Response<dynamic> response;
    try {
      response = await _dio.get<dynamic>(path, queryParameters: query);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
    return JavaResponse.data(response.data);
  }
}
