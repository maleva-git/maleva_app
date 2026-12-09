import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/features/job_handling/job_handling_models.dart';

/// How CS handles a job, from the same Java APIs the web uses (changes js1-js4). Company and person come from the
/// sign-in on the server; a refusal is an [ApiFailure] with the server's message.
class JobHandlingApi {
  JobHandlingApi(this._dio);

  final Dio _dio;

  /// `GET /api/sale-orders/{id}/history`: the job's changes (status, fields, cancel reason, holds) and its RTIs.
  Future<JobHistory> history(int saleOrderId) async =>
      JobHistory.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/sale-orders/$saleOrderId/history'))));

  /// `GET /api/sale-orders/cancel-reasons`: the fixed list of reasons.
  Future<List<CancelReasonOption>> cancelReasons() async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/sale-orders/cancel-reasons')))
          .map(CancelReasonOption.fromJava)
          .toList();

  /// `GET /api/sale-orders/{id}/cancel-reason`: whether the job is cancelled and the reason given (code null = none).
  Future<JobCancelReason> cancelReason(int saleOrderId) async => JobCancelReason.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('/api/sale-orders/$saleOrderId/cancel-reason'))));

  /// `PUT /api/sale-orders/{id}/cancel-reason`: only a cancelled job; kept in the job history.
  Future<JobCancelReason> saveCancelReason(int saleOrderId, {required String reason, String? note}) async =>
      JobCancelReason.fromJava(JsonRead.map(await _send(() => _dio.put<dynamic>(
          '/api/sale-orders/$saleOrderId/cancel-reason',
          data: {'reason': reason, 'note': note == null || note.trim().isEmpty ? null : note.trim()}))));

  /// `GET /api/sale-orders/{id}/handled-by`: the job's owner and whether the signed-in person may change it.
  Future<JobHandler> handledBy(int saleOrderId) async => JobHandler.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('/api/sale-orders/$saleOrderId/handled-by'))));

  /// `PUT /api/sale-orders/{id}/handled-by`: a team leader, Admin or Super Admin moves the job to [employeeId].
  Future<JobHandler> changeHandledBy(int saleOrderId, int employeeId) async => JobHandler.fromJava(JsonRead.map(
      await _send(() => _dio.put<dynamic>('/api/sale-orders/$saleOrderId/handled-by', data: {'employeeId': employeeId}))));

  /// `GET /api/customers/handler-people`: who can handle a job or customer.
  Future<List<HandlerPerson>> handlerPeople() async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/customers/handler-people')))
          .map(HandlerPerson.fromJava)
          .where((p) => p.id > 0 && p.name.isNotEmpty)
          .toList();

  /// `GET /api/sale-orders/workload`: open jobs per Handled by person, each waiting / on time / stuck with its reason.
  Future<Workload> workload() async =>
      Workload.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/sale-orders/workload'))));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
