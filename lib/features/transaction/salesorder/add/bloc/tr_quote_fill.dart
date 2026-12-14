import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/boat_or_berth.dart';
import 'package:maleva/core/finance/money_round.dart';

/// TR fill from the quotation (change qp1-tr-fill; owner 2026-11-23). The same rules as the web's
/// `quoted-prices/utils/trFill.ts` and `hooks/useTrQuoteFill.ts`: on a TR job the TRANSPORTATION line
/// takes the customer's quoted rate for the truck size on the job's route. A new job is filled by
/// itself (an empty line, or the line is added), with Undo; a saved job only offers "Use". A rate CS
/// typed is never changed. Nothing is saved until the job is saved.

bool _sameRate(double a, double b) => (a - b).abs() <= 0.005;

/// The quantity text the server reads the truck from: the Quantity field first (it may say "2X40FT"),
/// then the Truck Size field ("3 Tonner").
String trQuantityText(String quantity, String truckSize) =>
    [quantity.trim(), truckSize.trim()].where((t) => t.isNotEmpty).join(' / ');

/// The request for the job on the screen; null unless the bill type is TR, the customer is chosen, a
/// route is typed and the quantity, truck size or weight says something.
TrFillRequest? trFillRequestOf({
  required String billType,
  required int customerId,
  required int jobTypeId,
  required Map<String, dynamic> loadedMaster,
  required String lPort,
  required String oPort,
  required String origin,
  required String destination,
  required String quantity,
  required String truckSize,
  required String weight,
  int saleOrderId = 0,
}) {
  final bill = billType.trim().toUpperCase();
  final from = origin.trim();
  final to = destination.trim();
  final qty = trQuantityText(quantity, truckSize);
  final kg = weight.trim();
  if (bill != 'TR' || customerId <= 0 || (from.isEmpty && to.isEmpty) || (qty.isEmpty && kg.isEmpty)) return null;
  return TrFillRequest(
    billType: bill,
    customerId: customerId,
    jobTypeId: jobTypeId,
    symbolId: JsonRead.integer(loadedMaster['symbolId']),
    port: lPort.trim().isNotEmpty ? lPort.trim() : oPort.trim(),
    origin: from,
    destination: to,
    quantity: qty,
    weight: kg,
    saleOrderId: saleOrderId,
  );
}

/// What this screen filled, so Undo can put it back. [added] true: the line was added (Undo takes it
/// out); false: an existing line got the rate (Undo puts back [prevRate] and [prevQty]).
class TrApplied {
  const TrApplied({
    required this.itemId,
    required this.added,
    required this.rate,
    required this.qty,
    this.prevRate = 0,
    this.prevQty = 0,
  });

  final int itemId;
  final bool added;
  final double rate;
  final int qty;
  final double prevRate;
  final double prevQty;
}

/// The note under the items: the quotation's answer and what was done with it.
class TrQuoteNote {
  const TrQuoteNote({
    required this.key,
    required this.fill,
    required this.extras,
    this.applied,
    this.undone = false,
    this.stale = false,
    this.how,
  });

  /// The request key this answer belongs to.
  final String key;
  final TrFill? fill;
  final List<TrExtra> extras;
  final TrApplied? applied;
  final bool undone;

  /// The truck or route changed and the quotation has another price (or none) now, but the earlier
  /// fill is still on the line.
  final bool stale;

  /// How the applied rate got on the line: AUTO, USE or USE_BILLED (the accuracy log); null when nothing is applied.
  final String? how;

  TrQuoteNote copyWith({TrApplied? applied, bool clearApplied = false, bool? undone, bool? stale, String? how}) => TrQuoteNote(
        key: key,
        fill: fill,
        extras: extras,
        applied: clearApplied ? null : (applied ?? this.applied),
        undone: undone ?? this.undone,
        stale: stale ?? this.stale,
        how: clearApplied ? null : (how ?? this.how),
      );
}

/// What filling would do: SET the rate (and trucks) on the transport line when it has no rate yet - or
/// still has the rate this screen filled before - ADD the line when the job has none, or nothing (null)
/// when CS typed their own rate.
sealed class TrFillAction {
  const TrFillAction();
}

class TrFillAdd extends TrFillAction {
  const TrFillAdd();
}

class TrFillSet extends TrFillAction {
  const TrFillSet(this.index, {required this.setQty});
  final int index;
  final bool setQty;
}

int _indexOf(List<int> productIds, int itemId) => productIds.indexOf(itemId);

TrFillAction? trFillAction(List<SaleEditDetailModel> lines, List<int> productIds, TrFill fill, TrApplied? last) {
  final index = _indexOf(productIds, fill.itemId);
  if (index < 0 || index >= lines.length) return const TrFillAdd();
  final line = lines[index];
  final rate = line.SalesRate;
  final ours = last != null && last.itemId == fill.itemId && _sameRate(rate, last.rate);
  if (rate > 0 && !ours) return null;
  if (_sameRate(rate, fill.rate) && line.ItemQty == fill.qty) return null;
  final qty = line.ItemQty;
  return TrFillSet(index, setQty: ours || qty <= 0 || (qty == 1 && fill.qty > 1));
}

/// A line with a new quantity and rate; the amount follows as the Add button works it out (GST in the
/// amount, tax amount 0 - salesorderadd_bloc `_buildProduct`).
SaleEditDetailModel withQtyRate(SaleEditDetailModel l, double qty, double rate) {
  final net = qty * rate;
  final amount = roundMoney(l.TaxPercent != 0 ? net + net * l.TaxPercent / 100 : net);
  return SaleEditDetailModel(l.Id, l.SDId, l.SaleOrderMasterRefId, l.ItemMasterRefId, l.MRP, l.PurchaseRate, qty,
      l.DiscPer, l.DiscAmount, l.LandingCost, l.TaxPercent, l.TaxAmount, rate, l.NetSalesRate, amount, l.ProductCode,
      l.ProductName, l.UOM, amount, l.CurrencyValue);
}

/// A new line for [itemId] at [qty] × [rate], the same shape the Add button builds. [products] are the
/// shared product list rows (`id`, `productCode`, `productName`); [name] is used when the product is not in it.
SaleEditDetailModel newLine(int itemId, double qty, double rate, List<Map<String, dynamic>> products,
    {required String name, required double currencyValue}) {
  Map<String, dynamic>? product;
  for (final row in products) {
    if (JsonRead.integer(row['id']) == itemId) {
      product = row;
      break;
    }
  }
  final code = (product?['productCode']?.toString() ?? '').trim();
  final productName = (product?['productName']?.toString() ?? '').trim();
  final blank = SaleEditDetailModel(0, 0, itemId, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, code,
      productName.isNotEmpty ? productName : name, '', 0.0, currencyValue);
  return withQtyRate(blank, qty, rate);
}

/// The result of filling: the lines, their product ids and what was done (null: nothing changed).
class TrFilled {
  const TrFilled(this.lines, this.productIds, this.applied);
  final List<SaleEditDetailModel> lines;
  final List<int> productIds;
  final TrApplied? applied;
}

/// Fills [fill] into the lines. [force] (the Use button) sets the rate and trucks whatever the line has.
TrFilled applyTrFill(
  List<SaleEditDetailModel> lines,
  List<int> productIds,
  TrFill fill, {
  required bool force,
  required TrApplied? last,
  required List<Map<String, dynamic>> products,
  required double currencyValue,
}) {
  final index = _indexOf(productIds, fill.itemId);
  final TrFillAction? action = force
      ? (index < 0 || index >= lines.length ? const TrFillAdd() : TrFillSet(index, setQty: true))
      : trFillAction(lines, productIds, fill, last);
  if (action == null) return TrFilled(lines, productIds, null);
  if (action is TrFillAdd) {
    final line = newLine(fill.itemId, fill.qty.toDouble(), fill.rate, products,
        name: fill.itemName.isNotEmpty ? fill.itemName : 'TRANSPORTATION', currencyValue: currencyValue);
    return TrFilled([...lines, line], [...productIds, fill.itemId],
        TrApplied(itemId: fill.itemId, added: true, rate: fill.rate, qty: fill.qty));
  }
  final set = action as TrFillSet;
  final old = lines[set.index];
  final next = List<SaleEditDetailModel>.from(lines);
  next[set.index] = withQtyRate(old, set.setQty ? fill.qty.toDouble() : old.ItemQty, fill.rate);
  return TrFilled(next, productIds, TrApplied(
      itemId: fill.itemId, added: false, rate: fill.rate, qty: fill.qty, prevRate: old.SalesRate, prevQty: old.ItemQty));
}

/// Undo: takes out the line that was added, or puts back the rate and quantity the line had.
OrderLines undoTrFill(List<SaleEditDetailModel> lines, List<int> productIds, TrApplied a) {
  final index = _indexOf(productIds, a.itemId);
  if (index < 0 || index >= lines.length) return OrderLines(lines, productIds);
  if (a.added) {
    return OrderLines([...lines]..removeAt(index), [...productIds]..removeAt(index));
  }
  final next = List<SaleEditDetailModel>.from(lines);
  next[index] = withQtyRate(lines[index], a.prevQty, a.prevRate);
  return OrderLines(next, productIds);
}

/// Whether the line this screen filled still has the filled rate (CS has not changed it since).
bool stillOurs(List<SaleEditDetailModel> lines, List<int> productIds, TrApplied a) {
  final index = _indexOf(productIds, a.itemId);
  return index >= 0 && index < lines.length && _sameRate(lines[index].SalesRate, a.rate);
}

/// The note after a new answer: what was filled now ([filled]), else the earlier fill while its rate is
/// still on the line.
TrQuoteNote noteAfter(String key, TrFillResult result, TrApplied? filled, TrQuoteNote? before,
    List<SaleEditDetailModel> lines, List<int> productIds) {
  final keep = filled == null && before != null && before.applied != null && !before.undone ? before.applied : null;
  final applied = filled ?? (keep != null && stillOurs(lines, productIds, keep) ? keep : null);
  return TrQuoteNote(
    key: key,
    fill: result.fill,
    extras: result.extras,
    applied: applied,
    how: filled != null ? 'AUTO' : (applied != null ? (before?.how ?? 'AUTO') : null),
    stale: filled == null && applied != null && (result.fill == null || !_sameRate(result.fill!.rate, applied.rate)),
  );
}

/// The accuracy log entry after a save (cc-04, the web's trLogEntryOf): what the fill gave and what CS did
/// (AUTO, USE, USE_BILLED, UNDONE, SHOWN); null when nothing was offered.
Map<String, dynamic>? trLogEntry(TrQuoteNote? note) {
  final f = note?.fill;
  if (note == null || f == null) return null;
  final action = note.undone ? 'UNDONE' : (note.applied != null ? (note.how ?? 'AUTO') : 'SHOWN');
  return {
    'itemId': f.itemId,
    'source': f.source,
    'quotationNo': f.quotationNo.isEmpty ? null : f.quotationNo,
    'route': f.route.isEmpty ? null : f.route,
    'truck': f.truck.isEmpty ? null : f.truck,
    'trucks': f.qty,
    'givenRate': f.rate,
    'billedRate': f.billedRate,
    'filledRate': note.applied != null && !note.undone ? note.applied!.rate : null,
    'action': action,
  };
}

String trMoney(double v) {
  final fixed = v.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '$whole.${parts[1]}';
}

/// "QT0111/2026 · KLIA TO PTP · 3 TON" (quotation) or "KLIA TO PTP · 3 TON" (last jobs)
String trWhere(TrFill f) => [if (f.source != kTrSourceJobs) f.quotationNo, f.route, f.truck]
    .where((t) => t.trim().isNotEmpty)
    .join(' · ');

/// "TR0030, TR0029"
String trJobsText(List<TrJob> jobs) => jobs.map((j) => j.jobNo).where((n) => n.isNotEmpty).join(', ');

/// "quotation QT0111/2026 · KLIA TO PTP · 3 TON" or "the last 2 jobs (TR0030, TR0029) · NILAI TO NORTHPORT · 1 TON"
String trSourceText(TrFill f) => f.source == kTrSourceJobs
    ? 'the last ${f.jobs.length} jobs (${trJobsText(f.jobs)})${trWhere(f).isEmpty ? '' : ' · ${trWhere(f)}'}'
    : 'quotation ${trWhere(f)}';

/// "TRANSPORTATION 2 × 1,600.00"
String trFillText(TrFill f) => '${f.itemName.isNotEmpty ? f.itemName : 'Transport'} ${f.qty} × ${trMoney(f.rate)}';
