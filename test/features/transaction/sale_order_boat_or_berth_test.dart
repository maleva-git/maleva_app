import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/boat_or_berth.dart';

SaleEditDetailModel _line(int productId, String code, String name, {double qty = 2, double rate = 95}) =>
    SaleEditDetailModel(0, 0, productId, 0, 0, 0, qty, 0, 0, 0, 0, 0, rate, 0, qty * rate, code, name, '', qty * rate, 1);

const _products = <Map<String, dynamic>>[
  {'id': 54, 'productCode': 'BOARD', 'productName': 'BOARDING CHARGES', 'saleRate': 60},
  {'id': 71, 'productCode': 'BOAT', 'productName': 'SUPPLY CARGO BOAT', 'saleRate': 0},
  {'id': 14, 'productCode': 'PTW', 'productName': 'PTW', 'saleRate': 95},
];

void main() {
  group('berth or boat', () {
    test('shows the saved choice', () {
      expect(berthOrBoatOf('berth', ''), 'BERTH');
      expect(berthOrBoatOf('BOAT', 'MALEVA'), 'BOAT');
      expect(berthOrBoatOf(null, null), '');
    });

    test('an order saved with a boat name before the choice existed was a boat', () {
      expect(berthOrBoatOf('', 'AGENT'), 'BOAT');
    });

    test('keeps the boat name only for BOAT', () {
      expect(boatNameToSave('BOAT', ' MALEVA '), 'MALEVA');
      expect(boatNameToSave('BERTH', 'MALEVA'), '');
      expect(boatNameToSave('', 'MALEVA'), '');
    });
  });

  group('boarding charge line', () {
    test('is added as a new last line at 54 and leaves the other lines as they are', () {
      final ptw = _line(14, 'PTW', 'PTW');
      final result = withProductByCode([ptw], [14], _products, kBoardingChargeCode,
          rate: kBoardingChargeRate, currencyValue: 1);

      expect(result.added, 'BOARDING CHARGES');
      expect(result.lines, hasLength(2));
      expect(identical(result.lines.first, ptw), isTrue);
      expect(result.lines.last.ProductCode, 'BOARD');
      expect(result.lines.last.SalesRate, 54);
      expect(result.lines.last.ItemQty, 0);
      expect(result.productIds, [14, 54]);
    });

    test('is not added twice', () {
      final once = withProductByCode([], [], _products, 'BOARD', rate: 54, currencyValue: 1);
      final again = withProductByCode(once.lines, once.productIds, _products, 'BOARD', rate: 54, currencyValue: 1);
      expect(again.added, '');
      expect(again.lines, hasLength(1));
    });

    test('says so when the product is not in the list', () {
      final result = withProductByCode([], [], _products, 'NOPE', rate: 1, currencyValue: 1);
      expect(result.notInProductList, isTrue);
      expect(result.lines, isEmpty);
    });

    test('only the boarding line is taken out, and the ids stay in step', () {
      final lines = [_line(14, 'PTW', 'PTW'), _line(54, 'BOARD', 'BOARDING CHARGES'), _line(71, 'BOAT', 'SUPPLY CARGO BOAT')];
      final result = withoutProductCode(lines, [14, 54, 71], 'BOARD');
      expect(result.lines.map((l) => l.ProductCode), ['PTW', 'BOAT']);
      expect(result.productIds, [14, 71]);
    });

    test('nothing changes when the order has no boarding line', () {
      final lines = [_line(14, 'PTW', 'PTW')];
      final result = withoutProductCode(lines, [14], 'BOARD');
      expect(identical(result.lines, lines), isTrue);
    });
  });
}
