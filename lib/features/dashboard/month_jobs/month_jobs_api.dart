import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'month_jobs_models.dart';

/// `GET /api/dashboard/month-jobs/{comId}` (change mjs1-month-jobs-by-status): the CEO and Super Admin only; the
/// server refuses others with its message.
class MonthJobsApi {
  MonthJobsApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  /// [type] 1 all / 2 with invoice / 3 without invoice; [range] both days included (at most a year).
  Future<MonthJobs> range({required int type, required DayRange range}) async {
    try {
      final r = await _dio.get<dynamic>('/api/dashboard/month-jobs/${_companyId()}',
          queryParameters: {'type': type, 'from': range.fromParam, 'to': range.toParam});
      return MonthJobs.fromJava(JsonRead.map(JavaResponse.data(r.data)));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
