import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// What the ZB paper ("INVOICE AND PACKING LIST") will print, as the server worked it out from the job
/// (Java `ZbPaperFields`, read as it answers).
class ZbPaperFields {
  const ZbPaperFields({
    this.invoiceNo = '',
    this.date = '',
    this.malevaAddress = const [],
    this.portLabel = '',
    this.consignorName = '',
    this.consignorAddress = '',
    this.description = '',
    this.packages = '',
    this.weightKg,
    this.valueRm,
    this.currency = '',
    this.rate,
    this.declaredValue,
  });

  factory ZbPaperFields.fromJava(Map<String, dynamic> m) => ZbPaperFields(
        invoiceNo: JsonRead.string(m['invoiceNo']),
        date: JsonRead.string(m['date']),
        malevaAddress: [
          for (final line in (m['malevaAddress'] as List? ?? const []))
            if (JsonRead.string(line).trim().isNotEmpty) JsonRead.string(line).trim(),
        ],
        portLabel: JsonRead.string(m['portLabel']).trim(),
        consignorName: JsonRead.string(m['consignorName']),
        consignorAddress: JsonRead.string(m['consignorAddress']),
        description: JsonRead.string(m['description']),
        packages: JsonRead.string(m['packages']),
        weightKg: _number(m['weightKg']),
        valueRm: _number(m['valueRm']),
        currency: JsonRead.string(m['currency']),
        rate: _number(m['rate']),
        declaredValue: _number(m['declaredValue']),
      );

  /// The job number.
  final String invoiceNo;

  /// The paper date, `yyyy-MM-dd`.
  final String date;

  /// Maleva's address for the job's port (head office for a port with no own address).
  final List<String> malevaAddress;

  /// The port's name printed under the address ("WEST PORT", "NORTH PORT"); empty for any other port.
  final String portLabel;
  final String consignorName;
  final String consignorAddress;
  final String description;

  /// The packages text ("5 PKGS"): what was typed on the paper, else the job's quantity.
  final String packages;
  final double? weightKg;

  /// The value in RM after the rate.
  final double? valueRm;

  /// The CIPL currency (MYR, USD, EUR ...).
  final String currency;
  final double? rate;

  /// The value as typed from the CIPL, before the rate.
  final double? declaredValue;

  static double? _number(dynamic value) => value == null ? null : double.tryParse(value.toString());
}

/// `GET /api/sale-orders/{id}/zb-paper/check`: what stops the paper, what to look at, and what it will print.
class ZbPaperCheck {
  const ZbPaperCheck({
    required this.ready,
    this.missing = const [],
    this.warnings = const [],
    this.fields = const ZbPaperFields(),
    this.quantitySupported = false,
  });

  factory ZbPaperCheck.fromJava(Map<String, dynamic> m) {
    List<String> texts(dynamic l) => [
          for (final v in (l as List? ?? const []))
            if (JsonRead.string(v).trim().isNotEmpty) JsonRead.string(v).trim(),
        ];
    final missing = texts(m['missing']);
    return ZbPaperCheck(
      ready: JsonRead.boolean(m['ready']) && missing.isEmpty,
      missing: missing,
      warnings: texts(m['warnings']),
      fields: ZbPaperFields.fromJava(JsonRead.map(m['fields'])),
      quantitySupported: JsonRead.boolean(m['quantitySupported']),
    );
  }

  final bool ready;

  /// Plain-English blockers ("Consignor address missing"); any one stops the print.
  final List<String> missing;

  /// Things to look at, which do not stop the print.
  final List<String> warnings;
  final ZbPaperFields fields;

  /// False until the server can store packages and weight for the paper; they then come from the job.
  final bool quantitySupported;
}

/// The ZB paper of one sale order, on the shared Java endpoints the web uses (change `zb-paper-in-app`).
/// A refusal is an [ApiFailure] with the server's message.
class ZbPaperApi {
  ZbPaperApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  Map<String, dynamic> get _company => {'companyId': _companyId()};

  Future<ZbPaperCheck> check(int saleOrderId) async {
    try {
      final r = await _dio.get<dynamic>('/api/sale-orders/$saleOrderId/zb-paper/check', queryParameters: _company);
      return ZbPaperCheck.fromJava(JsonRead.map(JavaResponse.data(r.data)));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// Saves the job's paper fields and answers the new check.
  Future<ZbPaperCheck> saveFields(int saleOrderId, Map<String, dynamic> body) async {
    try {
      final r = await _dio.put<dynamic>('/api/sale-orders/$saleOrderId/zb-paper/fields',
          queryParameters: _company, data: body);
      return ZbPaperCheck.fromJava(JsonRead.map(JavaResponse.data(r.data)));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// The PDF bytes. Not ready: the server's own sentence ("The ZB paper is not ready: ...").
  Future<List<int>> pdf(int saleOrderId) async {
    try {
      final r = await _dio.get<List<int>>('/api/sale-orders/$saleOrderId/zb-paper.pdf',
          queryParameters: _company,
          options: Options(responseType: ResponseType.bytes, headers: {'Accept': 'application/pdf, application/json'}));
      final bytes = r.data ?? const <int>[];
      if (bytes.length < 5 || String.fromCharCodes(bytes.take(4)) != '%PDF') {
        throw ApiFailure(_messageOf(bytes) ?? 'The ZB paper did not come back as a PDF');
      }
      return bytes;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is List<int>) {
        final message = _messageOf(body);
        if (message != null) throw ApiFailure(message, statusCode: e.response?.statusCode);
      }
      throw JavaResponse.fromDio(e);
    }
  }

  /// The message of a JSON answer that came back as bytes.
  static String? _messageOf(List<int> bytes) {
    try {
      final body = jsonDecode(utf8.decode(bytes));
      if (body is! Map) return null;
      return JsonRead.stringOrNull(body['Message']) ?? JsonRead.stringOrNull(body['message']);
    } catch (_) {
      return null;
    }
  }
}
