import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'cs_board_models.dart';

/// The CS job board on the shared Java `/api/cs-board` (CsBoardController + CsBoardV2Controller), the same endpoints
/// the React board uses. The company and the caller come from the token; answers are read as Java sends them
/// (`ApiResponse` `Data1`). A refusal is an [ApiFailure] with the server's message and status (403 = view only,
/// 409 = the v2 SQL is not run yet).
class CsBoardApi {
  CsBoardApi(this._dio, {int Function()? companyId}) : _companyId = companyId ?? (() => 0);

  static const _base = '/api/cs-board';

  final Dio _dio;
  final int Function() _companyId;

  /// `GET /api/cs-board`: [employeeId] whose board (null: mine), [scope] me | team | all, [lane] one lane or null,
  /// [vessel] TODAY | TOMORROW | LATER | PAST or null, [q] free text.
  /// [completedDays]: how far back closed jobs go (the closed sheet; null = the server's week).
  Future<CsBoard> board(
          {int? employeeId, String scope = 'me', String? lane, String? vessel, String q = '', int? completedDays}) async =>
      CsBoard.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>(_base, queryParameters: {
            if (employeeId != null) 'employeeId': employeeId,
            if (scope != 'me') 'scope': scope.toLowerCase(),
            if (lane != null) 'lane': lane,
            if (vessel != null) 'vessel': vessel.toLowerCase(),
            if (q.trim().isNotEmpty) 'q': q.trim(),
            if (completedDays != null) 'completedDays': completedDays,
          }))));

  /// `PATCH /{id}/fields` (a job) or `/enquiries/{id}/fields`: board field name → typed text; blank clears.
  Future<CsRow> updateFields(CsRow row, Map<String, String> fields) async => _row(await _send(() => _dio.patch<dynamic>(
      row.isEnquiry ? '$_base/enquiries/${row.id}/fields' : '$_base/${row.id}/fields',
      data: {'fields': fields})));

  /// `POST /{id}/events` {type, note}: a quick action on a job (COLLECTED, AT_WAREHOUSE, ONBOARD_DONE, FILES_SENT,
  /// POD_SENT, NOTE).
  Future<CsRow> recordEvent(int id, String type, {String? note}) async =>
      _row(await _send(() => _dio.post<dynamic>('$_base/$id/events', data: {'type': type, 'note': note})));

  /// The job's own statuses for the Status picker, in step order (`GET /api/job-status-options?saleOrderId=`: its job
  /// type's list, no JOB COMPLET), the same list as the web board and the CS dashboard. When the job type has no
  /// list, the company's statuses (`GET /api/job-status-master/select/{companyId}/`), so the picker is never empty.
  Future<List<CsOption>> statusChoices(int saleOrderId) async {
    final own = csStatusOptions(
        await _send(() => _dio.get<dynamic>('/api/job-status-options', queryParameters: {'saleOrderId': saleOrderId})));
    if (own.isNotEmpty) return own;
    try {
      return csStatusOptions(await _send(() => _dio.get<dynamic>('/api/job-status-master/select/${_companyId()}/')));
    } on ApiFailure catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  /// The normal sale order status change (`PUT /api/sale-orders/{id}/status?companyId=&jStatus=`), as the web board
  /// and the CS dashboard: the status history and status mail stay the same. Answers the job's fresh board row (found
  /// by its job number) or null when the board does not show it.
  Future<CsRow?> changeStatus(CsRow row, int statusId) async {
    await _send(() => _dio.put<dynamic>('/api/sale-orders/${row.id}/status',
        queryParameters: {'companyId': _companyId(), 'jStatus': statusId}));
    final fresh = await board(scope: 'all', q: row.jobNo);
    return fresh.rows.where((r) => !r.isEnquiry && r.id == row.id).firstOrNull;
  }

  /// `GET /{id}/preview`: the sale order's details and the job's trucks from Planning (the web board's hover window).
  Future<CsJobPreview> preview(int id) async =>
      CsJobPreview.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/$id/preview'))));

  /// `GET /{id}/timeline` or `/enquiries/{id}/timeline`.
  Future<List<CsTimelineEntry>> timeline(CsRow row) async => JsonRead.listOfMaps(await _send(
          () => _dio.get<dynamic>(row.isEnquiry ? '$_base/enquiries/${row.id}/timeline' : '$_base/${row.id}/timeline')))
      .map(CsTimelineEntry.fromJava)
      .toList();

  /// `PUT /{JOB|ENQUIRY}/{id}/mark` {color, label}: the row colour; an empty colour clears it.
  Future<CsRow> setMark(CsRow row, String color, String label) async =>
      _row(await _send(() => _dio.put<dynamic>('$_base/${row.kind}/${row.id}/mark',
          data: {'color': color, 'label': label.trim().isEmpty ? null : label.trim()})));

  /// `POST /enquiries` (QuickEnquiryRequest): customer and job type required. Dates as "yyyy-MM-ddTHH:mm:ss".
  Future<CsRow> createEnquiry(Map<String, dynamic> body) async =>
      _row(await _send(() => _dio.post<dynamic>('$_base/enquiries', data: body)));

  /// `POST /enquiries/{id}/confirm` {jobNo}: the enquiry became this job; answers the job's row.
  Future<CsRow> confirmEnquiry(int id, String jobNo) async => _row(await _send(
      () => _dio.post<dynamic>('$_base/enquiries/$id/confirm', data: {'saleOrderId': null, 'jobNo': jobNo.trim()})));

  /// `POST /enquiries/{id}/cancel`.
  Future<void> cancelEnquiry(int id) async => _send(() => _dio.post<dynamic>('$_base/enquiries/$id/cancel'));

  // ─── v2 ───

  /// `PUT /{job|enquiry}/{id}/extra` (ExtraRequest): only the given parts change; "" clears. [followUpDate]
  /// yyyy-MM-dd; [values] key = field id.
  Future<CsRow> updateExtra(CsRow row,
          {String? group, String? nextStep, String? followUpDate, Map<String, String>? values}) async =>
      _row(await _send(() => _dio.put<dynamic>('$_base/${row.kind.toLowerCase()}/${row.id}/extra', data: {
            if (group != null) 'group': group,
            if (nextStep != null) 'nextStep': nextStep,
            if (followUpDate != null) 'followUpDate': followUpDate,
            if (values != null) 'values': values,
          })));

  /// `GET /views`: my own and the company's shared views. An older backend without it (404 / 405) has none.
  Future<List<CsSavedView>> views() async {
    try {
      return JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/views')))
          .map(CsSavedView.fromJava)
          .toList();
    } on ApiFailure catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) return const [];
      rethrow;
    }
  }

  /// `POST /views` {name, shared, config}: [config] is the JSON text (sent as text; the server stores it as given).
  Future<CsSavedView> createView(String name, bool shared, String config) async =>
      CsSavedView.fromJava(JsonRead.map(await _send(
          () => _dio.post<dynamic>('$_base/views', data: {'name': name.trim(), 'shared': shared, 'config': config}))));

  /// `DELETE /views/{id}`.
  Future<void> deleteView(int id) async => _send(() => _dio.delete<dynamic>('$_base/views/$id'));

  /// `GET /todos?employeeId=` (null: mine): open first, then done of the last 7 days. 403 for a colleague unless a
  /// leader.
  Future<List<CsTodo>> todos({int? employeeId}) async => JsonRead.listOfMaps(await _send(
          () => _dio.get<dynamic>('$_base/todos', queryParameters: {if (employeeId != null) 'employeeId': employeeId})))
      .map(CsTodo.fromJava)
      .toList();

  /// `POST /todos` {text, group, dueDate}.
  Future<CsTodo> createTodo(String text, {String? group, String? dueDate}) async =>
      CsTodo.fromJava(JsonRead.map(await _send(() => _dio.post<dynamic>('$_base/todos', data: {
            'text': text.trim(),
            if (group != null && group.trim().isNotEmpty) 'group': group.trim(),
            if (dueDate != null && dueDate.isNotEmpty) 'dueDate': dueDate,
          }))));

  /// `PATCH /todos/{id}`: only the given parts; "" clears group / due date.
  Future<CsTodo> updateTodo(int id, {String? text, String? group, String? dueDate, bool? done}) async =>
      CsTodo.fromJava(JsonRead.map(await _send(() => _dio.patch<dynamic>('$_base/todos/$id', data: {
            if (text != null) 'text': text,
            if (group != null) 'group': group,
            if (dueDate != null) 'dueDate': dueDate,
            if (done != null) 'done': done,
          }))));

  /// `DELETE /todos/{id}`.
  Future<void> deleteTodo(int id) async => _send(() => _dio.delete<dynamic>('$_base/todos/$id'));

  static CsRow _row(dynamic data) => CsRow.fromJava(JsonRead.map(data));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}

/// The master lists the detail page picks from: the company's customers, job types and trucks (the shared
/// `/api/customers/options`, `/api/job-type-master/jobtypes`, `/api/truck-combo`).
abstract class CsBoardLookups {
  Future<List<CsOption>> customers();
  Future<List<CsOption>> jobTypes();
  Future<List<CsOption>> trucks();
}

/// Status rows as picker options, in the server's order (the job's steps); rows without an id or a name dropped.
List<CsOption> csStatusOptions(dynamic data) => [
      for (final m in JsonRead.listOfMaps(data))
        if (JsonRead.integer(m['id'] ?? m['Id']) > 0 && JsonRead.string(m['name'] ?? m['statusName']).trim().isNotEmpty)
          CsOption(JsonRead.integer(m['id'] ?? m['Id']), JsonRead.string(m['name'] ?? m['statusName']).trim()),
    ];
