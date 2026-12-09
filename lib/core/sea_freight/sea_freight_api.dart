import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/sea_freight/sea_freight_models.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Sea freight look-ups from the shared Java API the web uses. FCL / LCL and containers themselves are read and
/// saved with the sale order (`seaFreight`).
class SeaFreightApi {
  SeaFreightApi(this._dio);

  final Dio _dio;

  /// `GET /api/sale-orders/sea-freight/job-types`.
  Future<SeaJobTypes> jobTypes() async =>
      SeaJobTypes.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/sale-orders/sea-freight/job-types'))));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
