import 'dart:io';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'daily_report_models.dart';

/// Who may open My Daily Report: the CS roles (100 Super Admin, 200 Admin, 300 Customer Service), as on the web.
const Set<int> dailyReportRoleIds = {100, 200, 300};

/// CS daily report (rp1) on the shared Java `/api/daily-reports`, the same API as the web pages. The company and the
/// person come from the sign-in; the answers are read as Java sends them (`ApiResponse` `Data1`).
class DailyReportApi {
  DailyReportApi(this._dio);

  static const _base = '/api/daily-reports';

  final Dio _dio;

  /// `GET /me?date=`: my report for the day (a draft with live figures until submitted).
  Future<DailyReport> me(String date) async =>
      _report(await _send(() => _dio.get<dynamic>('$_base/me', queryParameters: {'date': date})));

  /// `PUT /me`: save the enquiry ticks, follow-ups, remarks, yesterday's ticks and added jobs.
  Future<DailyReport> save(Map<String, dynamic> body) async =>
      _report(await _send(() => _dio.put<dynamic>('$_base/me', data: body)));

  /// `POST /me/refresh?date=`: read the system figures again.
  Future<DailyReport> refresh(String date) async =>
      _report(await _send(() => _dio.post<dynamic>('$_base/me/refresh', queryParameters: {'date': date})));

  /// `POST /me/submit`: body as [save]. The server refuses (with its reason) e.g. when POD proof is missing.
  Future<DailyReport> submit(Map<String, dynamic> body) async =>
      _report(await _send(() => _dio.post<dynamic>('$_base/me/submit', data: body)));

  /// `GET /team?date=`: the leader's people for the day; empty for someone who leads no one.
  Future<DrTeamDay> team(String date) async => DrTeamDay.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/team', queryParameters: {'date': date}))));

  /// `GET /history?employeeId=&from=&to=` (no employee = me).
  Future<List<DrHistoryRow>> history({int? employeeId, required String from, required String to}) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/history', queryParameters: {
                if (employeeId != null) 'employeeId': employeeId,
                'from': from,
                'to': to,
              })))
          .map(DrHistoryRow.fromJava)
          .toList();

  /// `GET /job-search?q=`: "Add a job" (job number contains [q], 3+ letters).
  Future<List<DrJob>> jobSearch(String q) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/job-search', queryParameters: {'q': q.trim()})))
          .map(DrJob.fromJava)
          .toList();

  /// `GET /problem-pick?kind=DRIVER|TRUCK&q=`: Maleva's drivers / trucks for a problem's "Who / what" (15 at most;
  /// empty [q] = the first ones A to Z).
  Future<List<DrPick>> pick(String kind, String q) async => JsonRead.listOfMaps(
          await _send(() => _dio.get<dynamic>('$_base/problem-pick', queryParameters: {'kind': kind, 'q': q.trim()})))
      .map(DrPick.fromJava)
      .toList();

  /// `POST /me/pod-proof` (multipart): [kind] PICTURE (a picture of the request) or POD (the POD itself).
  Future<DailyReport> podProof(
      {required String date, required int saleOrderId, required String kind, required File file}) async {
    final form = FormData.fromMap({
      'date': date,
      'saleOrderId': '$saleOrderId',
      'kind': kind,
      'file': await MultipartFile.fromFile(file.path,
          filename: 'pod-proof${_extensionOf(file.path)}', contentType: _imageType(file.path)),
    });
    return _report(await _send(() => _dio.post<dynamic>('$_base/me/pod-proof',
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2)))));
  }

  /// `GET /{id}`: one report, read-only (own, a member of my team, or any for the owner roles).
  Future<DailyReport> byId(int id) async => _report(await _send(() => _dio.get<dynamic>('$_base/$id')));

  /// `POST /{id}/seen` {comment, rating}: the leader ticks Seen; the report is locked after. [rating] GOOD / OK /
  /// NEEDS_WORK or null (optional).
  Future<DailyReport> seen(int id, String comment, {String? rating}) async =>
      _report(await _send(() => _dio.post<dynamic>('$_base/$id/seen', data: {'comment': comment, 'rating': rating})));

  /// `GET /trend?employeeId=&from=&to=` (no employee = me; 92 days at most): the member's days from saved reports.
  Future<DrTrend> trend({int? employeeId, required String from, required String to}) async =>
      DrTrend.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/trend', queryParameters: {
            if (employeeId != null) 'employeeId': employeeId,
            'from': from,
            'to': to,
          }))));

  /// `POST /{id}/problems/reply` {key, reply}: the member's leader answers one problem (also after Seen).
  Future<DailyReport> replyProblem(int id, String key, String reply) async =>
      _report(await _send(() => _dio.post<dynamic>('$_base/$id/problems/reply', data: {'key': key, 'reply': reply})));

  static DailyReport _report(dynamic data) => DailyReport.fromJava(JsonRead.map(data));

  static String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    final ext = dot < 0 ? '' : path.substring(dot).toLowerCase();
    return ext.length > 1 && ext.length <= 5 ? ext : '.jpg';
  }

  static DioMediaType _imageType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return DioMediaType('image', 'png');
    if (lower.endsWith('.webp')) return DioMediaType('image', 'webp');
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) return DioMediaType('image', 'heic');
    return DioMediaType('image', 'jpeg');
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
