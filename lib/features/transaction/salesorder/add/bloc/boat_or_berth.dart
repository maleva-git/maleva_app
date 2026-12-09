import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';

/// Berth or Boat (owner 2026-11-17): how the cargo reaches the vessel, asked on the Loading Vessel
/// section and on the Off Vessel section. Only for BOAT the form asks whose boat it is. The same
/// rules as the web's `sale-order/model/boatOrBerth.ts` and `model/portItems.ts`.
const String kBerth = 'BERTH';
const String kBoat = 'BOAT';
const List<String> kBerthOrBoat = [kBerth, kBoat];

/// Whose boat: Maleva's own or the agent's (legacy Common.js BoatList).
const String kBoatMaleva = 'MALEVA';
const List<String> kBoatNames = [kBoatMaleva, 'AGENT'];

/// Vessel Status (owner 2026-11-24): chosen per vessel side, a note only (web: VESSEL_STATUS_OPTIONS).
/// The Clearance Date as 'yyyy-MM-dd' from what the server sent ('2026-11-30' or with a time after it); '' when
/// it is not a day.
String clearanceDayOf(String value) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value.trim());
  return m == null ? '' : m.group(0)!;
}

/// 'yyyy-MM-dd' shown as 'dd-MM-yyyy'; '' stays ''.
String clearanceDayText(String day) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(day);
  return m == null ? '' : '${m[3]}-${m[2]}-${m[1]}';
}

const List<String> kVesselStatuses = ['PUMPING', 'ON ARRIVAL', 'BOAT SUPPLY'];

/// The product added when the loading side boat is Maleva's own: BOARDING CHARGES at 54
/// (legacy `FillItemsCode('BOARD', 0, 54)`). Picking BOAT alone adds no line (owner 2026-11-18).
const String kBoardingChargeCode = 'BOARD';
const double kBoardingChargeRate = 54;

String _upper(Object? value) => (value?.toString() ?? '').trim().toUpperCase();

/// The choice to show for a loaded order. An order saved before the choice existed may hold a
/// boat name with no choice: that was a boat.
String berthOrBoatOf(Object? saved, Object? boatName) {
  final choice = _upper(saved);
  if (choice == kBerth || choice == kBoat) return choice;
  return _upper(boatName).isEmpty ? '' : kBoat;
}

/// The boat name to save: kept only for BOAT, so an order by berth never carries a boat.
String boatNameToSave(String choice, String boatName) => _upper(choice) == kBoat ? boatName.trim() : '';

/// The item lines of an order: the lines and, beside them, each line's product id (the form keeps
/// the two lists in step).
class OrderLines {
  const OrderLines(this.lines, this.productIds, {this.added = '', this.notInProductList = false});

  final List<SaleEditDetailModel> lines;
  final List<int> productIds;

  /// The name of the product added now, else ''.
  final String added;

  /// True when no product has the wanted code, so nothing could be added.
  final bool notInProductList;
}

bool _hasCode(SaleEditDetailModel line, String code) => _upper(line.ProductCode) == _upper(code);

/// Adds the product with [code] as a new last line at [rate], unless a line already has it (by
/// code or by product id). No other line is changed. [products] are the rows of the shared product
/// list (`id`, `productCode`, `productName`). The quantity is left for the user, as on the web.
OrderLines withProductByCode(
  List<SaleEditDetailModel> lines,
  List<int> productIds,
  List<Map<String, dynamic>> products,
  String code, {
  required double rate,
  required double currencyValue,
}) {
  if (lines.any((line) => _hasCode(line, code))) return OrderLines(lines, productIds);
  Map<String, dynamic>? product;
  for (final row in products) {
    if (_upper(row['productCode']) == _upper(code)) {
      product = row;
      break;
    }
  }
  final id = int.tryParse(product?['id']?.toString() ?? '') ?? 0;
  if (product == null || id <= 0) return OrderLines(lines, productIds, notInProductList: true);
  if (productIds.contains(id)) return OrderLines(lines, productIds);

  final name = (product['productName']?.toString() ?? '').trim();
  // the same shape the Add button builds (salesorderadd_bloc `_buildProduct`), quantity and amount still 0
  final line = SaleEditDetailModel(
      0, 0, id, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, rate, 0.0, 0.0,
      (product['productCode']?.toString() ?? code).trim(), name, '', 0.0, currencyValue);
  return OrderLines([...lines, line], [...productIds, id], added: name);
}

/// Takes out the line(s) of the product with [code]; every other line stays as it is.
OrderLines withoutProductCode(List<SaleEditDetailModel> lines, List<int> productIds, String code) {
  if (!lines.any((line) => _hasCode(line, code))) return OrderLines(lines, productIds);
  final keptLines = <SaleEditDetailModel>[];
  final keptIds = <int>[];
  for (var i = 0; i < lines.length; i++) {
    if (_hasCode(lines[i], code)) continue;
    keptLines.add(lines[i]);
    if (i < productIds.length) keptIds.add(productIds[i]);
  }
  return OrderLines(keptLines, keptIds);
}
