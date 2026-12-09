import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// One company licence or agreement with its expiry, as the backend's `LicenseRow` writes it
/// (`id, lDate, licenseName, expiryDate, category, active`; dates ISO `yyyy-MM-dd`).
class LicenseRecord {
  const LicenseRecord({
    required this.id,
    required this.lDate,
    required this.licenseName,
    required this.expiryDate,
    required this.category,
    required this.active,
  });

  factory LicenseRecord.fromJson(Map<String, dynamic> j) => LicenseRecord(
        id: JsonRead.integer(j['id']),
        lDate: JsonRead.date(j['lDate']),
        licenseName: JsonRead.string(j['licenseName']),
        expiryDate: JsonRead.date(j['expiryDate']),
        category: JsonRead.stringOrNull(j['category']),
        active: JsonRead.integer(j['active'], fallback: activeYes),
      );

  /// `Active` as the .NET page and the web page use it: 1 on, 0 off (2 = deleted, never listed).
  static const int activeYes = 1;
  static const int activeNo = 0;

  /// The categories of the .NET and web form.
  static const List<String> categories = ['LICENSE', 'AGREEMENT'];

  final int id;
  final DateTime? lDate;
  final String licenseName;
  final DateTime? expiryDate;
  final String? category;
  final int active;

  bool get isActive => active != activeNo;

  /// Red on the web once the expiry day has passed (today itself is not expired).
  bool isExpired(DateTime today) {
    final e = expiryDate;
    if (e == null) return false;
    return DateTime(e.year, e.month, e.day).isBefore(DateTime(today.year, today.month, today.day));
  }
}

/// The licences shown, as the web page filters them: name contains the text, the category, and (when on) the
/// expiry day inside from–to.
List<LicenseRecord> filterLicences(
  List<LicenseRecord> rows, {
  String search = '',
  String? category,
  DateTime? expiryFrom,
  DateTime? expiryTo,
}) {
  final text = search.trim().toLowerCase();
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  return rows.where((r) {
    if (text.isNotEmpty && !r.licenseName.toLowerCase().contains(text)) return false;
    if (category != null && category.isNotEmpty && r.category != category) return false;
    if (expiryFrom != null || expiryTo != null) {
      final e = r.expiryDate;
      if (e == null) return false;
      if (expiryFrom != null && day(e).isBefore(day(expiryFrom))) return false;
      if (expiryTo != null && day(e).isAfter(day(expiryTo))) return false;
    }
    return true;
  }).toList();
}

/// The shared Java License Master endpoints (the web's `/LicenseMaster` page and the HR admin dashboard use the
/// same ones; company from the sign-in). A refusal is an `ApiFailure` with the server's message.
class LicenseMasterApi {
  LicenseMasterApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  static final DateFormat _iso = DateFormat('yyyy-MM-dd');

  /// `GET /api/license-master/rows?companyId=` — the company's licences that are not deleted.
  Future<List<LicenseRecord>> list() async {
    final data = await _call(() => _dio.get<dynamic>('/api/license-master/rows', queryParameters: {'companyId': _companyId()}));
    return JsonRead.listOfMaps(data).map(LicenseRecord.fromJson).toList();
  }

  /// `POST /api/license-master/rows` — adds when [id] is null, otherwise edits that licence. Answers the saved row.
  Future<LicenseRecord> save({
    int? id,
    required DateTime lDate,
    required String licenseName,
    required DateTime expiryDate,
    String? category,
    bool active = true,
  }) async {
    final data = await _call(() => _dio.post<dynamic>('/api/license-master/rows', data: {
          'id': id,
          'companyId': _companyId(),
          'lDate': _iso.format(lDate),
          'licenseName': licenseName.trim(),
          'category': (category == null || category.isEmpty) ? null : category,
          'expiryDate': _iso.format(expiryDate),
          'active': active ? LicenseRecord.activeYes : LicenseRecord.activeNo,
        }));
    return LicenseRecord.fromJson(JsonRead.map(data));
  }

  /// `DELETE /api/license-master/rows/{id}?companyId=` — hides the licence for good (Active = 2).
  Future<void> delete(int id) async {
    await _call(() => _dio.delete<dynamic>('/api/license-master/rows/$id', queryParameters: {'companyId': _companyId()}));
  }

  Future<dynamic> _call(Future<Response<dynamic>> Function() send) async {
    try {
      final response = await send();
      return JavaResponse.data(response.data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
