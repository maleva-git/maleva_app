import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

// The charges hint (cc1 step 3, owner 2026-11-23): the charges this customer usually pays on similar jobs that the
// job on the screen does not have yet. The shared `POST /api/charges-check/hint` the web's sale order calls
// (ChargeCheckController.hint); read only, never blocks a save (change sale-order-review-before-save).

/// The job as typed now, as the web's `hintRequestOf` builds it.
class ChargesHintRequest {
  const ChargesHintRequest({
    required this.jobId,
    required this.customerId,
    required this.jobTypeId,
    required this.port,
    required this.origin,
    required this.destination,
    required this.vessel,
    required this.saleDate,
    required this.itemIds,
    required this.weight,
    required this.symbolId,
  });

  /// Null for a new job.
  final int? jobId;
  final int customerId;
  final int jobTypeId;
  final String port;
  final String origin;
  final String destination;
  final String vessel;

  /// `2026-12-05`.
  final String saleDate;

  /// Distinct, sorted, > 0.
  final List<int> itemIds;
  final String weight;
  final int symbolId;

  /// Null until the customer and job type are chosen (the web asks nothing then).
  static ChargesHintRequest? of({
    required int jobId,
    required int customerId,
    required int jobTypeId,
    required String lPort,
    required String oPort,
    required String origin,
    required String destination,
    required String vessel,
    required String saleDate,
    required Iterable<int> itemIds,
    required String weight,
    required int symbolId,
  }) {
    if (customerId <= 0 || jobTypeId <= 0) return null;
    final ids = itemIds.where((id) => id > 0).toSet().toList()..sort();
    final date = saleDate.trim();
    return ChargesHintRequest(
      jobId: jobId > 0 ? jobId : null,
      customerId: customerId,
      jobTypeId: jobTypeId,
      port: lPort.trim().isNotEmpty ? lPort.trim() : oPort.trim(),
      origin: origin.trim(),
      destination: destination.trim(),
      vessel: vessel.trim(),
      saleDate: date.length > 10 ? date.substring(0, 10) : date,
      itemIds: ids,
      weight: weight.trim(),
      symbolId: symbolId,
    );
  }

  Map<String, dynamic> toJava() => {
        'jobId': jobId,
        'customerId': customerId,
        'jobTypeId': jobTypeId,
        'port': port,
        'origin': origin,
        'destination': destination,
        'vessel': vessel,
        'saleDate': saleDate,
        'itemIds': itemIds,
        'weight': weight,
        'symbolId': symbolId,
      };
}

/// One charge usually paid on similar jobs (Java `ChargeCheckService.Missing`).
class UsualCharge {
  const UsualCharge({
    required this.itemId,
    required this.name,
    required this.jobsWith,
    required this.jobs,
    required this.rate,
    required this.rateMin,
    required this.rateMax,
    required this.varies,
  });

  final int itemId;
  final String name;
  final int jobsWith;
  final int jobs;
  final double rate;
  final double rateMin;
  final double rateMax;
  final bool varies;

  factory UsualCharge.fromJava(Map<String, dynamic> m) => UsualCharge(
        itemId: JsonRead.integer(m['itemId']),
        name: JsonRead.string(m['name']),
        jobsWith: JsonRead.integer(m['jobsWith']),
        jobs: JsonRead.integer(m['jobs']),
        rate: JsonRead.number(m['rate']),
        rateMin: JsonRead.number(m['rateMin']),
        rateMax: JsonRead.number(m['rateMax']),
        varies: JsonRead.boolean(m['varies']),
      );

  /// `RM 450.00` or `RM 400.00–500.00` when it varies (as the web's `rateText`, without the currency).
  String get rateText {
    String f(double v) => v.toStringAsFixed(2);
    if (varies && rateMax > rateMin) return '${f(rateMin)}–${f(rateMax)}';
    return f(rate);
  }
}

/// Java `ChargeCheckService.Hint`.
class ChargesHint {
  const ChargesHint({required this.enabled, required this.comparedJobs, required this.comparedLabel, required this.missing});

  /// False when the owner switched the hint off.
  final bool enabled;
  final int comparedJobs;
  final String comparedLabel;
  final List<UsualCharge> missing;

  static const ChargesHint none = ChargesHint(enabled: false, comparedJobs: 0, comparedLabel: '', missing: []);

  factory ChargesHint.fromJava(dynamic raw) {
    final m = JsonRead.map(raw);
    return ChargesHint(
      enabled: JsonRead.boolean(m['enabled']),
      comparedJobs: JsonRead.integer(m['comparedJobs']),
      comparedLabel: JsonRead.string(m['comparedLabel']),
      missing: [for (final x in JsonRead.listOfMaps(m['missing'])) UsualCharge.fromJava(x)],
    );
  }
}

/// The job as typed now, for the customer's usual rates of its charges (the web's `ratesRequestOf`).
class ChargeRatesRequest {
  const ChargeRatesRequest({
    required this.customerId,
    required this.jobTypeId,
    required this.port,
    required this.origin,
    required this.destination,
    required this.weight,
    required this.symbolId,
    required this.itemIds,
    this.quantity = '',
  });

  final int customerId;
  final int jobTypeId;
  final String port;
  final String origin;
  final String destination;
  final String weight;
  final int symbolId;
  final List<int> itemIds;
  final String quantity;

  Map<String, dynamic> toJava() => {
        'customerId': customerId,
        'jobTypeId': jobTypeId,
        'port': port,
        'origin': origin,
        'destination': destination,
        'weight': weight,
        'symbolId': symbolId,
        'itemIds': itemIds,
        'quantity': quantity,
      };
}

/// One past rate (Java `RateSuggestService.Rate`): the rate, how many jobs used it, and the last job.
class SuggestedRate {
  const SuggestedRate({required this.rate, required this.uses, required this.jobNo, required this.day});
  final double rate;
  final int uses;
  final String jobNo;
  final String day;
}

/// The customer's quotation price for the charge on the job's route (Java `QuoteRules.Quoted`).
class QuotedRate {
  const QuotedRate({required this.rate, required this.quotationNo, required this.line});
  final double rate;
  final String quotationNo;
  final String line;
}

/// The suggestions for one charge (Java `RateSuggestService.ItemRates`): "as per receipt" (never guessed), or up to
/// three rates (best first), and the quoted price when there is one.
class ItemRates {
  const ItemRates({required this.itemId, required this.receipt, required this.label, required this.weak,
      required this.rates, this.quoted, this.level = ''});

  final int itemId;
  final bool receipt;

  /// Which rule found the rates (sent back in the rate log).
  final String level;

  /// Where the rates come from: "This customer, same route".
  final String label;
  final bool weak;
  final List<SuggestedRate> rates;
  final QuotedRate? quoted;

  factory ItemRates.fromJava(Map<String, dynamic> m) {
    final q = JsonRead.map(m['quoted']);
    return ItemRates(
      itemId: JsonRead.integer(m['itemId']),
      receipt: JsonRead.boolean(m['receipt']),
      level: JsonRead.string(m['level']),
      label: JsonRead.string(m['label']),
      weak: JsonRead.boolean(m['weak']),
      rates: [
        for (final r in JsonRead.listOfMaps(m['rates']))
          if (JsonRead.number(r['rate']) > 0)
            SuggestedRate(
              rate: JsonRead.number(r['rate']),
              uses: JsonRead.integer(r['uses']),
              jobNo: JsonRead.string(r['jobNo']),
              day: JsonRead.string(r['day']),
            ),
      ],
      quoted: JsonRead.number(q['rate']) > 0
          ? QuotedRate(
              rate: JsonRead.number(q['rate']),
              quotationNo: JsonRead.string(q['quotationNo']),
              line: JsonRead.string(q['line']),
            )
          : null,
    );
  }

  /// Java `Rates`: nothing when the owner switched the suggestions off.
  static List<ItemRates> listFromJava(dynamic raw) {
    final m = JsonRead.map(raw);
    if (!JsonRead.boolean(m['enabled'])) return const [];
    return [for (final x in JsonRead.listOfMaps(m['items'])) ItemRates.fromJava(x)];
  }
}

/// What the card showed for one charge and which rate CS tapped (Java `RateSuggestService.LogItem`, the web's
/// `RateLogItem`): [choice] 1-3 = a suggestion, 4 = the quoted price, null = no tap.
class RateLogItem {
  const RateLogItem({required this.itemId, required this.level, required this.weak, required this.rates, this.choice,
      this.quoted});

  final int itemId;
  final String level;
  final bool weak;
  final List<double> rates;
  final int? choice;
  final double? quoted;

  /// The suggestions shown for [r] (null when nothing was suggested, or it is billed as per receipt).
  static RateLogItem? shown(ItemRates r, {int? choice}) {
    if (r.receipt || (r.rates.isEmpty && r.quoted == null)) return null;
    return RateLogItem(itemId: r.itemId, level: r.level, weak: r.weak, rates: [for (final x in r.rates) x.rate],
        choice: choice, quoted: r.quoted?.rate);
  }

  RateLogItem chose(int c) => RateLogItem(itemId: itemId, level: level, weak: weak, rates: rates, choice: c, quoted: quoted);

  Map<String, dynamic> toJava() => {
        'itemId': itemId,
        'level': level.isEmpty ? null : level,
        'weak': weak,
        'rates': rates,
        'choice': choice,
        'quoted': quoted,
      };
}

class ChargesHintApi {
  ChargesHintApi(this._dio);

  final Dio _dio;

  /// `POST /api/charges-check/rates`: the customer's usual (and quoted) rates for the charges (read only).
  Future<List<ItemRates>> rates(ChargeRatesRequest request) async {
    try {
      final res = await _dio.post<dynamic>('/api/charges-check/rates', data: request.toJava());
      return ItemRates.listFromJava(JavaResponse.data(res.data));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// `POST /api/charges-check/rates/log` after a save: what was suggested and which rate was used (accuracy report).
  Future<void> logRates(int jobId, List<RateLogItem> items) async {
    try {
      await _dio.post<dynamic>('/api/charges-check/rates/log',
          data: {'jobId': jobId, 'items': [for (final i in items) i.toJava()]});
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// `POST /api/charges-check/hint`.
  Future<ChargesHint> hint(ChargesHintRequest request) async {
    try {
      final res = await _dio.post<dynamic>('/api/charges-check/hint', data: request.toJava());
      return ChargesHint.fromJava(JavaResponse.data(res.data));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
