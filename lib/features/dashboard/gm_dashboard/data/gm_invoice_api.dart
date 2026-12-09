import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_report.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'gm_invoice_models.dart';

/// The GM dashboard's customer invoices, from the shared Java `/api/gm-dashboard/invoices/*` the web uses too
/// (change `gm-invoice-dashboard`). The company comes from the token; the server answers 403 to anyone but GM
/// (role 2000) and Super Admin (role 100). Answers are `ApiResponse` `{IsSuccess, Message, Data1}`; a refusal is
/// thrown as [ApiFailure] with its status code.
class GmInvoiceApi {
  GmInvoiceApi(this._dio);

  final Dio _dio;

  static const _base = '/api/gm-dashboard/invoices';

  /// [month] is yyyy-MM.
  Future<GmSummary> summary(String month) async => GmSummary.fromJava(await _get('$_base/summary', {'month': month}));

  Future<GmInvoiceList> list(GmSearch search, {int limit = 200}) async =>
      GmInvoiceList.fromJava(await _get('$_base/list', search.query(limit)));

  /// Customers whose name has [text] (two letters at least), with their invoices ever.
  Future<List<GmCustomerMatch>> customers(String text) async =>
      GmCustomerMatch.listFromJava(await _get('$_base/customers', {'q': text}));

  /// Big customers, booking less, stopped, one job only (`GET /api/gm-dashboard/customers`).
  Future<GmCustomerReport> customerReport() async =>
      GmCustomerReport.fromJava(await _get('/api/gm-dashboard/customers', const {}));

  /// The full link of the invoice PDF: opens without sign-in for a few minutes, named after the invoice.
  Future<String> printUrl(int invoiceId) async {
    final data = JsonRead.map(await _get('$_base/$invoiceId/print-ticket', const {}));
    final path = JsonRead.stringOrNull(data['Url']) ?? JsonRead.stringOrNull(data['url']);
    if (path == null) throw const ApiFailure('The invoice PDF could not be prepared. Please try again.');
    return javaReportUrl(path);
  }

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
