import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// The TR job on the screen, as the shared `POST /api/quoted-prices/tr-fill` reads it (backend change
/// qp1-quoted-prices; the same call the web's sale order makes).
class TrFillRequest {
  const TrFillRequest({
    required this.billType,
    required this.customerId,
    required this.jobTypeId,
    required this.symbolId,
    required this.port,
    required this.origin,
    required this.destination,
    required this.quantity,
    required this.weight,
    this.saleOrderId = 0,
  });

  final String billType;
  final int customerId;
  final int jobTypeId;
  final int symbolId;
  final String port;
  final String origin;
  final String destination;

  /// The quantity text: "3 TONNER / 2 PKG", "2X40FT". The truck size is read from it.
  final String quantity;
  final String weight;

  /// The job being edited (its own lines are not counted as past jobs); 0 for a new job.
  final int saleOrderId;

  Map<String, dynamic> toJava() => {
        'billType': billType,
        'customerId': customerId,
        'jobTypeId': jobTypeId,
        'symbolId': symbolId,
        'port': port,
        'origin': origin,
        'destination': destination,
        'quantity': quantity,
        'weight': weight,
        'saleOrderId': saleOrderId,
      };

  /// Two requests with the same key ask the same question.
  String get key =>
      [billType, customerId, jobTypeId, symbolId, port, origin, destination, quantity, weight, saleOrderId].join('|');
}

/// A past job a rate comes from.
class TrJob {
  const TrJob({required this.jobId, required this.jobNo, required this.day});

  final int jobId;
  final String jobNo;
  final String day;

  factory TrJob.fromJava(Map<String, dynamic> m) =>
      TrJob(jobId: JsonRead.integer(m['jobId']), jobNo: JsonRead.string(m['jobNo']), day: JsonRead.string(m['day']));
}

/// QUOTATION: from the customer's quotation. JOBS: the customer's last 2 jobs on the same route and truck (they agree).
const String kTrSourceQuotation = 'QUOTATION';
const String kTrSourceJobs = 'JOBS';

/// The transport line to fill from the quotation.
class TrFill {
  const TrFill({
    required this.itemId,
    required this.itemName,
    required this.qty,
    required this.rate,
    required this.lineId,
    required this.quotationNo,
    required this.route,
    required this.line,
    required this.truck,
    required this.byWeight,
    this.source = kTrSourceQuotation,
    this.jobs = const [],
    this.billedRate,
    this.billedJobs = const [],
  });

  final int itemId;
  final String itemName;

  /// Number of trucks ("2X40FT" → 2), at least 1.
  final int qty;
  final double rate;
  final int lineId;
  final String quotationNo;
  final String route;
  final String line;

  /// "3 TON", "40 FT", "5 TON BONDED".
  final String truck;

  /// The truck came from the weight (the quantity named none).
  final bool byWeight;

  final String source;

  /// JOBS: the jobs the rate comes from, newest first.
  final List<TrJob> jobs;

  /// QUOTATION: the last 2 jobs on the route and truck agree on this other rate (the quotation may be out of date).
  final double? billedRate;
  final List<TrJob> billedJobs;

  /// The same line at another rate (Use the last billed rate).
  TrFill withRate(double r) => TrFill(itemId: itemId, itemName: itemName, qty: qty, rate: r, lineId: lineId,
      quotationNo: quotationNo, route: route, line: line, truck: truck, byWeight: byWeight, source: source, jobs: jobs,
      billedRate: billedRate, billedJobs: billedJobs);

  /// Null unless the answer names a product and a rate.
  static TrFill? fromJava(dynamic raw) {
    final m = JsonRead.map(raw);
    final itemId = JsonRead.integer(m['itemId']);
    final rate = JsonRead.number(m['rate']);
    if (itemId <= 0 || rate <= 0) return null;
    final qty = JsonRead.integer(m['qty']);
    return TrFill(
      itemId: itemId,
      itemName: JsonRead.string(m['itemName']),
      qty: qty < 1 ? 1 : qty,
      rate: rate,
      lineId: JsonRead.integer(m['lineId']),
      quotationNo: JsonRead.string(m['quotationNo']),
      route: JsonRead.string(m['route']),
      line: JsonRead.string(m['line']),
      truck: JsonRead.string(m['truck']),
      byWeight: JsonRead.boolean(m['byWeight']),
      source: JsonRead.string(m['source']) == kTrSourceJobs ? kTrSourceJobs : kTrSourceQuotation,
      jobs: [for (final j in JsonRead.listOfMaps(m['jobs'])) TrJob.fromJava(j)],
      billedRate: JsonRead.number(m['billedRate']) > 0 ? JsonRead.number(m['billedRate']) : null,
      billedJobs: [for (final j in JsonRead.listOfMaps(m['billedJobs'])) TrJob.fromJava(j)],
    );
  }
}

/// Another priced line on the route (seal, pass paper ...), offered with one click, never filled.
class TrExtra {
  const TrExtra({required this.itemId, required this.itemName, required this.rate, required this.line});

  final int itemId;
  final String itemName;
  final double rate;
  final String line;
}

class TrFillResult {
  const TrFillResult({required this.enabled, required this.fill, required this.extras});

  /// False when the owner switched the TR fill off (TR_QUOTE_FILL_ENABLED / QUOTED_PRICES_ENABLED).
  final bool enabled;
  final TrFill? fill;
  final List<TrExtra> extras;

  factory TrFillResult.fromJava(dynamic raw) {
    final m = JsonRead.map(raw);
    return TrFillResult(
      enabled: JsonRead.boolean(m['enabled']),
      fill: TrFill.fromJava(m['fill']),
      extras: [
        for (final e in JsonRead.listOfMaps(m['extras']))
          if (JsonRead.integer(e['itemId']) > 0 && JsonRead.number(e['rate']) > 0)
            TrExtra(
              itemId: JsonRead.integer(e['itemId']),
              itemName: JsonRead.string(e['itemName']),
              rate: JsonRead.number(e['rate']),
              line: JsonRead.string(e['line']),
            ),
      ],
    );
  }
}

/// A route + truck whose fill was often not the job's rate.
class TrWorst {
  const TrWorst({required this.route, required this.truck, required this.jobs, required this.right});
  final String route;
  final String truck;
  final int jobs;
  final int right;
}

/// One month of TR fills against the jobs' rates now (within 1%), the shared `GET /api/quoted-prices/tr-fill/report`
/// (cc-04). [ready] is false until the owner ran cc-04.
class TrReport {
  const TrReport({
    required this.ready,
    required this.month,
    required this.jobs,
    required this.right,
    required this.quotationJobs,
    required this.quotationRight,
    required this.pastJobs,
    required this.pastRight,
    required this.filled,
    required this.filledRight,
    required this.undone,
    required this.shownOnly,
    required this.warnings,
    required this.warningsQuotedRight,
    required this.warningsBilledRight,
    required this.worst,
  });

  final bool ready;
  final String month;
  final int jobs;
  final int right;
  final int quotationJobs;
  final int quotationRight;
  final int pastJobs;
  final int pastRight;
  final int filled;
  final int filledRight;
  final int undone;
  final int shownOnly;
  final int warnings;
  final int warningsQuotedRight;
  final int warningsBilledRight;
  final List<TrWorst> worst;

  factory TrReport.fromJava(dynamic raw) {
    final m = JsonRead.map(raw);
    int n(String k) => JsonRead.integer(m[k]);
    return TrReport(
      ready: JsonRead.boolean(m['ready']),
      month: JsonRead.string(m['month']),
      jobs: n('jobs'),
      right: n('right'),
      quotationJobs: n('quotationJobs'),
      quotationRight: n('quotationRight'),
      pastJobs: n('pastJobs'),
      pastRight: n('pastRight'),
      filled: n('filled'),
      filledRight: n('filledRight'),
      undone: n('undone'),
      shownOnly: n('shownOnly'),
      warnings: n('warnings'),
      warningsQuotedRight: n('warningsQuotedRight'),
      warningsBilledRight: n('warningsBilledRight'),
      worst: [
        for (final w in JsonRead.listOfMaps(m['worst']))
          TrWorst(
            route: JsonRead.string(w['route']),
            truck: JsonRead.string(w['truck']),
            jobs: JsonRead.integer(w['jobs']),
            right: JsonRead.integer(w['right']),
          ),
      ],
    );
  }
}

/// Quoted prices on the shared Java API (`/api/quoted-prices`, the endpoints the web uses). Company and
/// caller come from the token; answers are `ApiResponse` data, read as Java sends them.
class QuotedPricesApi {
  QuotedPricesApi(this._dio);

  final Dio _dio;

  /// `GET /api/quoted-prices/tr-fill/report?month=2026-11`: one month of TR fills against the jobs' rates now.
  Future<TrReport> trFillReport(String month) async {
    try {
      final res = await _dio.get<dynamic>('/api/quoted-prices/tr-fill/report', queryParameters: {'month': month});
      return TrReport.fromJava(JavaResponse.data(res.data));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// `POST /api/quoted-prices/tr-fill/log` after a save (cc-04): what the fill gave on job [jobId] and what CS did
  /// ([entry] as `toJava`); the server reads the saved rate from the job.
  Future<void> trFillLog(int jobId, Map<String, dynamic> entry) async {
    try {
      await _dio.post<dynamic>('/api/quoted-prices/tr-fill/log', data: {'jobId': jobId, ...entry});
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// `POST /api/quoted-prices/tr-fill`: the quoted transport line for the TR job, and the route's other lines.
  Future<TrFillResult> trFill(TrFillRequest request) async {
    try {
      final res = await _dio.post<dynamic>('/api/quoted-prices/tr-fill', data: request.toJava());
      return TrFillResult.fromJava(JavaResponse.data(res.data));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
