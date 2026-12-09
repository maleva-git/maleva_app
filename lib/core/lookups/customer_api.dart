import 'package:dio/dio.dart';
import 'package:maleva/core/lookups/master_response.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Customers from the shared Java `/api/customers` (the web Customer Master's API).
///
/// * [options]: pickers, from `GET /api/customers/options` (the port of .NET
///   CustomerApp/GetCustomer; change `lookups-on-shared-java-api`): the
///   company's active customers by name, `{id, customerName, companyCode, label}`.
/// * [select], [jobSummary], [paymentSummary]: the admin Customer tab (change
///   `admin-customer-tab`), read as the web list and Edit Customer read them.
/// * [slowing]: Customers booking less (change `customer-slowing-warning`).
/// * [get], [update], [currencies], [paymentTerms]: the app's customer edit (change `app-customer-edit`), on the
///   same `GET` / `PUT /api/customers/{id}` and dropdown lists as the web form.
class CustomerApi {
  CustomerApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  Future<List<Map<String, dynamic>>> options() async => JsonRead.listOfMaps(await MasterResponse.data(
      () => _dio.get<dynamic>('/api/customers/options', queryParameters: {'companyId': _companyId()})));

  /// Every customer of the company with its jobs, payments and status on each row
  /// (`POST /api/customers/select`, all rows at once as the web list asks).
  Future<List<Map<String, dynamic>>> select() async => JsonRead.listOfMaps(await MasterResponse.data(
      () => _dio.post<dynamic>('/api/customers/select', data: {
            'companyId': _companyId(),
            'startIndex': -1,
            'pageCount': 2000,
            'keyword': '',
            'column': 'All',
          }),
      emptyOn404: true));

  /// Customers booking less than their normal (customer slowing warning v1, `GET /api/customer-slowing`): the
  /// `ApiResponse` `Data1` page `{asOf, scored, slowingCount, missingPerMonth, rows}`, read as Java sends it.
  Future<Map<String, dynamic>> slowing() async {
    final Response<dynamic> response;
    try {
      response = await _dio.get<dynamic>('/api/customer-slowing', queryParameters: {'companyId': _companyId()});
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
    return JsonRead.map(JavaResponse.data(response.data));
  }

  /// The Job details box of Edit Customer (`GET /api/customers/{id}/job-summary`).
  Future<Map<String, dynamic>> jobSummary(int customerId) async => JsonRead.map(await MasterResponse.data(
      () => _dio.get<dynamic>('/api/customers/$customerId/job-summary', queryParameters: {'companyId': _companyId()})));

  /// The Payments box of Edit Customer (`GET /api/customers/{id}/payment-summary`).
  Future<Map<String, dynamic>> paymentSummary(int customerId) async => JsonRead.map(await MasterResponse.data(
      () => _dio.get<dynamic>('/api/customers/$customerId/payment-summary', queryParameters: {'companyId': _companyId()})));

  /// The full customer record (`GET /api/customers/{id}`), as Java sends it.
  Future<Map<String, dynamic>> get(int customerId) async =>
      JsonRead.map(await MasterResponse.data(() => _dio.get<dynamic>('/api/customers/$customerId')));

  /// Saves the full record (`PUT /api/customers/{id}`); answers the saved record. The server replaces every field,
  /// so [record] must be the whole customer, not only the changed fields.
  Future<Map<String, dynamic>> update(int customerId, Map<String, dynamic> record) async =>
      JsonRead.map(await MasterResponse.data(() => _dio.put<dynamic>('/api/customers/$customerId', data: record)));

  /// Currencies of the company (`GET /api/symbol-masters/select/company/{id}`): id and name.
  Future<List<({int id, String name})>> currencies() async => _options(
      await _list('/api/symbol-masters/select/company/${_companyId()}'), const ['sName', 'SName', 'name']);

  /// Payment terms of the company (`GET /api/payment-terms-master/company/{id}`): id and name.
  Future<List<({int id, String name})>> paymentTerms() async =>
      _options(await _list('/api/payment-terms-master/company/${_companyId()}'), const ['termsName', 'TermsName']);

  /// A list answer, bare or inside `{data: [...]}`.
  Future<List<Map<String, dynamic>>> _list(String path) async {
    try {
      final body = (await _dio.get<dynamic>(path)).data;
      return JsonRead.listOfMaps(body is Map ? body['data'] : body);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  static List<({int id, String name})> _options(List<Map<String, dynamic>> rows, List<String> nameKeys) => [
        for (final m in rows)
          if (JsonRead.integer(JsonRead.field(m, 'id')) > 0)
            (
              id: JsonRead.integer(JsonRead.field(m, 'id')),
              name: nameKeys.map((k) => JsonRead.stringOrNull(JsonRead.field(m, k))).whereType<String>().firstOrNull ?? '',
            ),
      ];
}
